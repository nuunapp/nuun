import 'dart:io';
import 'dart:typed_data';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:the_open_quran/services/quran_word_aligner.dart';

void runBenchmark({
  required String label,
  required String pcmPath,
  required List<String> words,
  required sherpa.OnlineRecognizer rec,
}) {
  final file = File(pcmPath);
  if (!file.existsSync()) {
    print('[$label] SKIPPED (missing $pcmPath)');
    return;
  }
  final cores = words.map(QuranWordAligner.normalizeWordCore).toList();
  final ends = List<bool>.filled(words.length, false);
  final stream = rec.createStream();
  final pcmBytes = file.readAsBytesSync();
  final bd = ByteData.sublistView(pcmBytes);
  final totalSamples = pcmBytes.length ~/ 2;

  int trackedIdx = -1;
  int consumedLen = 0;
  final sw = Stopwatch()..start();
  int chunks = 0;

  for (int off = 0; off < totalSamples; off += 5120) {
    final n = (off + 5120 <= totalSamples) ? 5120 : (totalSamples - off);
    final floats = Float32List(n);
    for (int i = 0; i < n; i++) {
      floats[i] = bd.getInt16((off + i) * 2, Endian.little) / 32768.0;
    }
    stream.acceptWaveform(samples: floats, sampleRate: 16000);
    while (rec.isReady(stream)) {
      rec.decode(stream);
    }
    chunks++;
    final fullSkel = QuranWordAligner.normalizeSkeleton(rec.getResult(stream).text);
    final res = QuranWordAligner.advanceTracker(
      fullSkel: fullSkel,
      wordCores: cores,
      isEndMarker: ends,
      currentTrackedIndex: trackedIdx,
      currentConsumedLen: consumedLen,
    );
    consumedLen = res.consumedLen;
    if (res.trackedIndex > trackedIdx) {
      trackedIdx = res.trackedIndex;
      print(
          '  [$label ${((off + n) / 16000.0).toStringAsFixed(2)}s] -> #$trackedIdx ${words[trackedIdx]} (core="${cores[trackedIdx]}")');
    }
  }
  sw.stop();
  final avgMs = chunks > 0 ? (sw.elapsedMilliseconds / chunks) : 0.0;
  print(
      '[$label] REACHED: ${trackedIdx + 1}/${words.length} words (final idx=$trackedIdx), avg ${avgMs.toStringAsFixed(1)} ms/chunk\n');
  stream.free();
}

void main() {
  sherpa.initBindings();
  final rec = sherpa.OnlineRecognizer(const sherpa.OnlineRecognizerConfig(
    feat: sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
    model: sherpa.OnlineModelConfig(
      zipformer2Ctc: sherpa.OnlineZipformer2CtcModelConfig(
        model: '/tmp/nuun_test/c16.onnx',
      ),
      tokens: '/tmp/nuun_test/tokens.txt',
      numThreads: 2,
      provider: 'cpu',
      debug: false,
    ),
    decodingMethod: 'greedy_search',
    enableEndpoint: false,
  ));

  runBenchmark(
    label: 'Al-Fatihah 1:1-1:3',
    pcmPath: '/tmp/nuun_test/fatihah.pcm',
    words: const [
      'بِسْمِ', 'ٱللَّهِ', 'ٱلرَّحْمَـٰنِ', 'ٱلرَّحِيمِ',
      'ٱلْحَمْدُ', 'لِلَّهِ', 'رَبِّ', 'ٱلْعَـٰلَمِينَ',
      'ٱلرَّحْمَـٰنِ', 'ٱلرَّحِيمِ',
    ],
    rec: rec,
  );

  runBenchmark(
    label: 'Al-Baqarah 2:2-2:5 (Tajwid + Uthmani)',
    pcmPath: '/tmp/nuun_test/baqarah.pcm',
    words: const [
      // 2:2
      'ذَٰلِكَ', 'ٱلْكِتَـٰبُ', 'لَا', 'رَيْبَ', 'فِيهِ', 'هُدًى', 'لِّلْمُتَّقِينَ',
      // 2:3
      'ٱلَّذِينَ', 'يُؤْمِنُونَ', 'بِٱلْغَيْبِ', 'وَيُقِيمُونَ', 'ٱلصَّلَوٰةَ', 'وَمِمَّا', 'رَزَقْنَـٰهُمْ', 'يُنفِقُونَ',
      // 2:4
      'وَٱلَّذِينَ', 'يُؤْمِنُونَ', 'بِمَآ', 'أُنزِلَ', 'إِلَيْكَ', 'وَمَآ', 'أُنزِلَ', 'مِن', 'قَبْلِكَ', 'وَبِٱلْـَٔاخِرَةِ', 'هُمْ', 'يُوقِنُونَ',
      // 2:5
      'أُو۟لَـٰٓئِكَ', 'عَلَىٰ', 'هُدًى', 'مِّن', 'رَّبِّهِمْ', 'وَأُو۟لَـٰٓئِكَ', 'هُمُ', 'ٱلْمُفْلِحُونَ',
    ],
    rec: rec,
  );

  rec.free();
}
