import 'package:flutter_test/flutter_test.dart';
import 'package:the_open_quran/models/dhikr_model.dart';
import 'package:the_open_quran/providers/update_provider.dart';
import 'package:the_open_quran/services/quran_word_aligner.dart';

void main() {
  group('QuranWordAligner normalization', () {
    test('normalizes Uthmani silent waw orthography to spoken skeleton', () {
      expect(QuranWordAligner.normalizeWordCore('ٱلصَّلَوٰةَ'), 'صله');
      expect(QuranWordAligner.normalizeWordCore('ٱلزَّكَوٰةَ'), 'زكه');
      expect(QuranWordAligner.normalizeWordCore('ٱلْحَيَوٰةَ'), 'حيه');
      expect(QuranWordAligner.normalizeWordCore('أُو۟لَـٰٓئِكَ'), 'ليك');
    });

    test('maps Zipformer long-vowel tokens to ي and و', () {
      expect(
        QuranWordAligner.normalizeSkeleton('الرحي\u06E6\u06E6م'),
        'لرحيم',
      );
      expect(
        QuranWordAligner.normalizeSkeleton('يوم\u06E5نون'),
        'يومونون',
      );
    });
  });

  group('QuranWordAligner Tajwid-aware matching', () {
    test('matches connected ta-marbuta (ت vs ه) and preserves remaining tail', () {
      // Spoken: "وبلاخرت هم يوقنون" (ت instead of ه on آخرة, followed by more words)
      final tail = QuranWordAligner.normalizeSkeleton('وبلاخرت هم يوقنون');
      final core = QuranWordAligner.normalizeWordCore('وَبِٱلْـَٔاخِرَةِ');
      final hit = QuranWordAligner.alignWordInTail(core, tail, maxNormCost: 0.34);

      expect(hit, isNotNull);
      // Must NOT consume the entire tail — "هميوقنون" must remain for subsequent words
      expect(hit!.endOffset, lessThan(tail.length));
      expect(tail.substring(hit.endOffset), contains('هميوقنون'));
    });

    test('recovers past a missed word without getting stuck', () {
      final words = ['ذَٰلِكَ', 'ٱلْكِتَـٰبُ', 'لَا', 'رَيْبَ', 'فِيهِ', 'هُدًى', 'لِّلْمُتَّقِينَ'];
      final cores = words.map(QuranWordAligner.normalizeWordCore).toList();
      final ends = List<bool>.filled(words.length, false);

      // Simulate Zipformer missing "هدى" during Idgham -> jumps cleanly to "للمتقين"
      final fullSkel = QuranWordAligner.normalizeSkeleton(
        'ذلك الكتاب لا ريب فيه للمتقين',
      );
      final res = QuranWordAligner.advanceTracker(
        fullSkel: fullSkel,
        wordCores: cores,
        isEndMarker: ends,
        currentTrackedIndex: -1,
        currentConsumedLen: 0,
      );
      expect(res.trackedIndex, 6);
    });

    test('does not false-jump past unrecited words on 2-letter particle', () {
      final words = ['بِسْمِ', 'ٱلرَّحْمَـٰنِ', 'ٱلرَّحِيمِ', 'لِلَّهِ'];
      final cores = words.map(QuranWordAligner.normalizeWordCore).toList();
      final ends = List<bool>.filled(words.length, false);

      // Only "بسم الله" spoken -> should match #0 (بسم) and NOT jump to #3 (لله)
      final fullSkel = QuranWordAligner.normalizeSkeleton('بسم الله');
      final res = QuranWordAligner.advanceTracker(
        fullSkel: fullSkel,
        wordCores: cores,
        isEndMarker: ends,
        currentTrackedIndex: -1,
        currentConsumedLen: 0,
      );
      expect(res.trackedIndex, 0);
    });
  });

  group('DhikrItem displayArabicTitle', () {
    test('uses explicit arabicTitle when provided', () {
      final item = buildDefaultDhikrList().first;
      expect(item.displayArabicTitle, 'سبحان الله');
    });

    test('falls back to first 3 words for custom dhikr without arabicTitle', () {
      final custom = DhikrItem(
        id: 'custom_1',
        title: 'Custom',
        arabic: 'اللهم إني أسألك علما نافعا ورزقا طيبا',
        target: 33,
      );
      expect(custom.displayArabicTitle, 'اللهم إني أسألك…');
    });
  });

  group('UpdateProvider version comparison', () {
    test('detects newer semver tags with or without v prefix', () {
      expect(UpdateProvider.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
      expect(UpdateProvider.isNewerVersion('1.1.0', '1.0.9'), isTrue);
      expect(UpdateProvider.isNewerVersion('v2.0.0', '1.9.9'), isTrue);
      expect(UpdateProvider.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
      expect(UpdateProvider.isNewerVersion('v1.0.0', '1.0.1'), isFalse);
      expect(UpdateProvider.isNewerVersion('v1.0.0+2', '1.0.0+1'), isFalse);
    });
  });
}
