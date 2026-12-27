import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../database/local_db.dart';
import '../services/quran_word_aligner.dart';
import '../services/zipformer_recognizer_stub.dart'
    if (dart.library.io) '../services/zipformer_recognizer_io.dart';

class VoiceProvider extends ChangeNotifier {
  static const _pcmMethod = MethodChannel('nuun/pcm');
  static const _pcmEvents = EventChannel('nuun/pcm_stream');

  // Public Quran-Lab 320ms c16 streaming Zipformer v3 INT8 ONNX (~69 MB, 2x faster on mobile)
  static const String modelUrl =
      'https://huggingface.co/halawanyAi/natlu-zipformer-p-arabic-v3-c16/resolve/main/zipformer_p_arabic_v3_c16.int8.onnx';
  static const String tokensUrl =
      'https://huggingface.co/Ahmedhodzic/zipformer_p-arabic-v3-web/resolve/main/tokens.txt';

  static const String _modelFileName = 'quran_zipformer_v3_c16_int8.onnx';
  static const String _tokensFileName = 'quran_zipformer_v3_tokens.txt';

  final ZipformerRecognizer _recognizer = ZipformerRecognizer();

  bool _isDownloaded = false;
  bool _isEnabled = false;
  bool _isDownloading = false;
  bool _downloadCancelled = false;
  double _downloadProgress = 0.0;
  bool _modelLoaded = false;
  bool _isListening = false;
  bool _readerFollowEnabled = false;
  bool _hifzRevealEnabled = false;
  String? _lastError;

  StreamSubscription<dynamic>? _pcmSub;
  StreamSubscription<String>? _textSub;
  Timer? _singleShotTimer;
  http.Client? _downloadClient;

  bool get isDownloaded => _isDownloaded;
  bool get isEnabled => _isEnabled;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  bool get isListening => _isListening;
  bool get readerFollowEnabled => _readerFollowEnabled && isVoiceReady;
  bool get hifzRevealEnabled => _hifzRevealEnabled && isVoiceReady;
  String? get lastError => _lastError;

  /// True only when downloaded AND explicitly enabled (OFF by default -> zero UI clutter)
  bool get isVoiceReady => !kIsWeb && _isDownloaded && _isEnabled;

  VoiceProvider() {
    _isEnabled = LocalDb.getVoiceEnabled;
    if (!kIsWeb) {
      _checkModelExists();
    }
  }

  void setReaderFollowEnabled(bool value) {
    if (_readerFollowEnabled == value) return;
    _readerFollowEnabled = value;
    if (!value) {
      stopListening();
    }
    notifyListeners();
  }

  void setHifzRevealEnabled(bool value) {
    if (_hifzRevealEnabled == value) return;
    _hifzRevealEnabled = value;
    if (value && !_readerFollowEnabled) {
      _readerFollowEnabled = true;
    }
    notifyListeners();
  }

  Future<File> _getModelFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/models/$_modelFileName');
  }

  Future<File> _getTokensFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/models/$_tokensFileName');
  }

  Future<void> _checkModelExists() async {
    try {
      // Auto-remove old Whisper / slower c8 model files if present
      final dir = await getApplicationSupportDirectory();
      for (final oldName in [
        'tarteel_whisper_base_q8.bin',
        'quran_whisper_base_q8_v2.bin',
        'quran_zipformer_v3_int8.onnx',
      ]) {
        final f = File('${dir.path}/models/$oldName');
        if (await f.exists()) await f.delete();
      }

      final mf = await _getModelFile();
      final tf = await _getTokensFile();
      final exists = await mf.exists() &&
          await tf.exists() &&
          await mf.length() > 20 * 1024 * 1024;
      _isDownloaded = exists;
      if (!exists && _isEnabled) {
        _isEnabled = false;
        LocalDb.setVoiceEnabled(false);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> downloadModel() async {
    if (kIsWeb || _isDownloading) return;
    _isDownloading = true;
    _downloadCancelled = false;
    _downloadProgress = 0.0;
    _lastError = null;
    notifyListeners();

    final client = http.Client();
    _downloadClient = client;
    try {
      final modelFile = await _getModelFile();
      final tokensFile = await _getTokensFile();
      await modelFile.parent.create(recursive: true);

      // 1. Download tiny tokens.txt (1.7 KB)
      final tokRes = await client.get(Uri.parse(tokensUrl));
      if (tokRes.statusCode != 200) {
        throw Exception('Failed to fetch tokens.txt (${tokRes.statusCode})');
      }
      await tokensFile.writeAsBytes(tokRes.bodyBytes, flush: true);

      // 2. Stream zipformer_p_arabic_v3.1.int8.onnx (~69 MB)
      final tmpFile = File('${modelFile.path}.part');
      final req = http.Request('GET', Uri.parse(modelUrl));
      final res = await client.send(req);
      if (res.statusCode != 200) {
        throw Exception('Download failed (${res.statusCode})');
      }
      final total = res.contentLength ?? (72710000);
      final sink = tmpFile.openWrite();
      int received = 0;

      await for (final chunk in res.stream) {
        if (_downloadCancelled) {
          await sink.close();
          if (await tmpFile.exists()) await tmpFile.delete();
          _isDownloading = false;
          _downloadProgress = 0.0;
          notifyListeners();
          return;
        }
        sink.add(chunk);
        received += chunk.length;
        final nextP = (received / total).clamp(0.0, 1.0);
        if ((nextP - _downloadProgress).abs() >= 0.01) {
          _downloadProgress = nextP;
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();
      if (await modelFile.exists()) await modelFile.delete();
      await tmpFile.rename(modelFile.path);

      _isDownloaded = true;
      _isEnabled = true;
      _isDownloading = false;
      _downloadProgress = 1.0;
      await LocalDb.setVoiceEnabled(true);
      notifyListeners();
    } catch (_) {
      _isDownloading = false;
      _downloadProgress = 0.0;
      _lastError = 'Download failed. Check internet and retry.';
      notifyListeners();
    } finally {
      client.close();
      _downloadClient = null;
    }
  }

  void cancelDownload() {
    _downloadCancelled = true;
    _downloadClient?.close();
  }

  Future<void> setEnabled(bool enabled) async {
    if (!_isDownloaded && enabled) return;
    _isEnabled = enabled;
    LocalDb.setVoiceEnabled(enabled);
    if (!enabled) {
      _readerFollowEnabled = false;
      _hifzRevealEnabled = false;
      await stopListening();
      _recognizer.dispose();
      _modelLoaded = false;
    }
    notifyListeners();
  }

  Future<void> deleteModel() async {
    await stopListening();
    _recognizer.dispose();
    _modelLoaded = false;
    try {
      final mf = await _getModelFile();
      final tf = await _getTokensFile();
      if (await mf.exists()) await mf.delete();
      if (await tf.exists()) await tf.delete();
    } catch (_) {}
    _isDownloaded = false;
    _isEnabled = false;
    _readerFollowEnabled = false;
    _hifzRevealEnabled = false;
    _downloadProgress = 0.0;
    await LocalDb.setVoiceEnabled(false);
    notifyListeners();
  }

  Future<bool> _ensureLoaded() async {
    if (kIsWeb || !_isDownloaded) return false;
    if (_modelLoaded) return true;
    try {
      final mf = await _getModelFile();
      final tf = await _getTokensFile();
      final ok = await _recognizer.load(mf.path, tf.path);
      _modelLoaded = ok;
      if (!ok) _lastError = 'Failed to load Zipformer model';
      return ok;
    } catch (e) {
      _lastError = 'Voice engine error: $e';
      return false;
    }
  }

  /// Reset the streaming CTC buffer (e.g., on page turn or dhikr count)
  void resetStream() {
    _recognizer.resetStream();
  }

  /// Start true 160ms streaming recognition on background Isolate.
  Future<bool> startListening({
    int chunkMs = 3400,
    bool singleShot = false,
    required void Function(String cumulativeText, bool isFinal) onText,
  }) async {
    if (!isVoiceReady) return false;
    await stopListening();

    final loaded = await _ensureLoaded();
    if (!loaded) return false;

    _recognizer.resetStream();
    String latestText = '';

    _textSub = _recognizer.textStream.listen((decoded) {
      latestText = decoded;
      if (!singleShot) {
        onText(latestText, false);
      }
    });

    _pcmSub = _pcmEvents.receiveBroadcastStream().listen((dynamic raw) {
      if (raw is Uint8List) {
        _recognizer.acceptPcm16(raw);
      }
    }, onError: (_) {
      stopListening();
    });

    try {
      await _pcmMethod.invokeMethod('startPcm');
      _lastError = null;
      _isListening = true;
      notifyListeners();

      if (singleShot) {
        _singleShotTimer = Timer(Duration(milliseconds: chunkMs), () async {
          final finalTxt = latestText;
          await stopListening();
          onText(finalTxt, true);
        });
      }
      return true;
    } on PlatformException catch (e) {
      _lastError = e.message ?? 'Microphone permission needed';
      await stopListening();
      notifyListeners();
      return false;
    } catch (e) {
      _lastError = 'Could not start mic: $e';
      await stopListening();
      notifyListeners();
      return false;
    }
  }

  Future<void> stopListening() async {
    _singleShotTimer?.cancel();
    _singleShotTimer = null;
    await _textSub?.cancel();
    _textSub = null;
    await _pcmSub?.cancel();
    _pcmSub = null;
    if (!kIsWeb) {
      try {
        await _pcmMethod.invokeMethod('stopPcm');
      } catch (_) {}
    }
    if (_isListening) {
      _isListening = false;
      notifyListeners();
    }
  }

  static String normalizeSkeleton(String s) =>
      QuranWordAligner.normalizeSkeleton(s);

  static String normalizeWordCore(String word) =>
      QuranWordAligner.normalizeWordCore(word);

  static double trigramScore(String spokenSkel, String targetSkel) =>
      QuranWordAligner.trigramScore(spokenSkel, targetSkel);
}
