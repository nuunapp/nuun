import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Runs sherpa_onnx OnlineRecognizer on a dedicated background Isolate
/// with single-slot backpressure coalescing so audio never queues up behind decoding.
class ZipformerRecognizer {
  Isolate? _isolate;
  SendPort? _workerPort;
  ReceivePort? _mainPort;
  StreamSubscription<dynamic>? _mainSub;
  Completer<bool>? _loadCompleter;
  String? _loadedModelPath;

  bool _workerBusy = false;
  int _generation = 0;
  final BytesBuilder _pendingPcm = BytesBuilder(copy: false);

  final StreamController<String> _textController =
      StreamController<String>.broadcast();

  Stream<String> get textStream => _textController.stream;

  Future<bool> load(String modelPath, String tokensPath) async {
    if (_isolate != null && _loadedModelPath == modelPath) {
      return true;
    }
    dispose();

    final mainPort = ReceivePort();
    _mainPort = mainPort;
    final readyCompleter = Completer<SendPort>();
    _loadCompleter = Completer<bool>();

    _mainSub = mainPort.listen((dynamic msg) {
      if (msg is SendPort) {
        if (!readyCompleter.isCompleted) readyCompleter.complete(msg);
      } else if (msg is Map) {
        final type = msg['type'];
        if (type == 'loaded') {
          final ok = msg['ok'] == true;
          if (_loadCompleter != null && !_loadCompleter!.isCompleted) {
            _loadCompleter!.complete(ok);
          }
        } else if (type == 'done') {
          final gen = msg['gen'] as int? ?? -1;
          final txt = msg['text'] as String?;
          if (gen == _generation && txt != null && !_textController.isClosed) {
            _textController.add(txt);
          }
          _workerBusy = false;
          _flushPending();
        }
      }
    });

    _isolate = await Isolate.spawn(_workerEntry, mainPort.sendPort);
    _workerPort = await readyCompleter.future;
    _workerPort!.send({
      'cmd': 'load',
      'model': modelPath,
      'tokens': tokensPath,
    });

    final ok = await _loadCompleter!.future;
    if (ok) {
      _loadedModelPath = modelPath;
    } else {
      dispose();
    }
    return ok;
  }

  void resetStream() {
    _generation++;
    _pendingPcm.clear();
    _workerPort?.send({'cmd': 'reset', 'gen': _generation});
  }

  void acceptPcm16(Uint8List pcm16Bytes) {
    if (_workerPort == null) return;
    _pendingPcm.add(pcm16Bytes);
    // Cap backlog to max 1.2s of audio (38400 bytes) so latency can NEVER drift
    if (_pendingPcm.length > 38400) {
      final all = _pendingPcm.takeBytes();
      _pendingPcm.add(Uint8List.sublistView(all, all.length - 38400));
    }
    _flushPending();
  }

  void _flushPending() {
    if (_workerBusy || _pendingPcm.isEmpty || _workerPort == null) return;
    final bytes = _pendingPcm.takeBytes();
    _workerBusy = true;
    _workerPort!.send({
      'cmd': 'pcm',
      'gen': _generation,
      'bytes': TransferableTypedData.fromList([bytes]),
    });
  }

  void dispose() {
    _pendingPcm.clear();
    _workerBusy = false;
    _workerPort?.send({'cmd': 'dispose'});
    _mainSub?.cancel();
    _mainSub = null;
    _mainPort?.close();
    _mainPort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _workerPort = null;
    _loadedModelPath = null;
  }

  static void _workerEntry(SendPort mainSendPort) {
    final workerPort = ReceivePort();
    mainSendPort.send(workerPort.sendPort);

    sherpa.OnlineRecognizer? recognizer;
    sherpa.OnlineStream? stream;
    bool bindingsDone = false;
    String lastEmitted = '';
    int currentGen = 0;

    workerPort.listen((dynamic msg) {
      if (msg is! Map) return;
      final cmd = msg['cmd'];

      if (cmd == 'load') {
        try {
          stream?.free();
          recognizer?.free();
          if (!bindingsDone) {
            sherpa.initBindings();
            bindingsDone = true;
          }
          final config = sherpa.OnlineRecognizerConfig(
            feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
            model: sherpa.OnlineModelConfig(
              zipformer2Ctc: sherpa.OnlineZipformer2CtcModelConfig(
                model: msg['model'] as String,
              ),
              tokens: msg['tokens'] as String,
              // 2 threads stays on big performance cores on Android ARM big.LITTLE
              numThreads: 2,
              provider: 'cpu',
              debug: false,
            ),
            decodingMethod: 'greedy_search',
            enableEndpoint: false,
          );
          recognizer = sherpa.OnlineRecognizer(config);
          stream = recognizer!.createStream();
          lastEmitted = '';
          mainSendPort.send({'type': 'loaded', 'ok': true});
        } catch (_) {
          mainSendPort.send({'type': 'loaded', 'ok': false});
        }
      } else if (cmd == 'reset') {
        currentGen = msg['gen'] as int? ?? (currentGen + 1);
        if (recognizer != null && stream != null) {
          recognizer!.reset(stream!);
          lastEmitted = '';
        }
      } else if (cmd == 'pcm') {
        final gen = msg['gen'] as int? ?? currentGen;
        final rec = recognizer;
        final st = stream;
        if (rec == null || st == null || gen != currentGen) {
          mainSendPort.send({'type': 'done', 'gen': gen, 'text': null});
          return;
        }
        final ttd = msg['bytes'] as TransferableTypedData;
        final bytes = ttd.materialize().asUint8List();
        if (bytes.length < 2) {
          mainSendPort.send({'type': 'done', 'gen': gen, 'text': null});
          return;
        }

        final nSamples = bytes.length ~/ 2;
        final bd = ByteData.sublistView(bytes);
        final floats = Float32List(nSamples);
        for (int i = 0; i < nSamples; i++) {
          floats[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
        }

        st.acceptWaveform(samples: floats, sampleRate: 16000);
        while (rec.isReady(st)) {
          rec.decode(st);
        }
        final txt = rec.getResult(st).text;
        String? out;
        if (txt != lastEmitted) {
          lastEmitted = txt;
          out = txt;
        }
        mainSendPort.send({'type': 'done', 'gen': gen, 'text': out});
      } else if (cmd == 'dispose') {
        stream?.free();
        stream = null;
        recognizer?.free();
        recognizer = null;
        workerPort.close();
      }
    });
  }
}
