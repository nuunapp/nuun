import 'dart:math' as math;

class WordAlignHit {
  final int endOffset;
  final double normCost;
  const WordAlignHit(this.endOffset, this.normCost);
}

class TrackerStepResult {
  final int trackedIndex;
  final int consumedLen;
  const TrackerStepResult(this.trackedIndex, this.consumedLen);
}

/// Pure-Dart Tajwid-aware Arabic phonetic normalizer & bounded local word aligner.
/// Shared by ReadingScreen (word tracker), CustomSearchBar (recite-to-meaning),
/// DhikrCounterScreen (voice dhikr), and unit/CLI benchmarks.
class QuranWordAligner {
  /// Converts Uthmani Quran script OR Zipformer spoken Arabic output into a
  /// normalized consonant skeleton:
  /// - Strips Uthmani silent waw before dagger alif (ٱلصَّلَوٰةَ -> صله, ٱلْحَيَوٰةَ -> حيه)
  ///   and silent waw with rounded zero (أُو۟لَـٰٓئِكَ -> ليك)
  /// - Maps Zipformer long-vowel tokens ۦ (U+06E6) -> ي, ۥ (U+06E5) -> و
  /// - Strips harakat, tajwid marks, spaces, and alef/hamza
  /// - Collapses consecutive identical consonants
  static String normalizeSkeleton(String s) {
    final mapped = s
        // Uthmani silent waw in الصلوٰة / الزكوٰة / الحيوٰة / الربوٰا / أو۟لئك
        .replaceAll('\u0648\u0670', '')
        .replaceAll('\u0648\u06DF', '')
        // Zipformer long-vowel tokens
        .replaceAll('\u06E6', 'ي')
        .replaceAll('\u06E5', 'و')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'[^بتثجحخدذرزسشصضطظعغفقكلمنهوي]'), '');
    if (mapped.isEmpty) return '';
    final buf = StringBuffer();
    int prev = -1;
    for (int i = 0; i < mapped.length; i++) {
      final c = mapped.codeUnitAt(i);
      if (c != prev) {
        buf.writeCharCode(c);
        prev = c;
      }
    }
    return buf.toString();
  }

  /// Word-level core for tracking: strips leading definite-article ل when
  /// >= 3 consonants remain so both sun letters (الرحمن -> رحمن) and moon
  /// letters (الحمد -> حمد) match consistently.
  static String normalizeWordCore(String word) {
    var s = normalizeSkeleton(word);
    if (s.length >= 4 && s.startsWith('ل')) {
      s = s.substring(1);
    }
    return s;
  }

  /// Phonetic substitution cost between two Arabic consonants (0.0 = exact, 1.0 = unrelated).
  /// Accounts for emphatic/plain pairs, Iqlab (ن↔م), and connected ta-marbuta (ه↔ت).
  static double _subCost(int a, int b) {
    if (a == b) return 0.0;
    // Emphatic / plain & common Tajwid / CTC confusion pairs
    if ((a == 0x062A && b == 0x0637) || (a == 0x0637 && b == 0x062A)) return 0.30; // ت ↔ ط
    if ((a == 0x062A && b == 0x0647) || (a == 0x0647 && b == 0x062A)) return 0.30; // ت ↔ ه (ة in wasl vs waqf)
    if ((a == 0x0633 && b == 0x0635) || (a == 0x0635 && b == 0x0633)) return 0.30; // س ↔ ص
    if ((a == 0x0633 && b == 0x062B) || (a == 0x062B && b == 0x0633)) return 0.35; // س ↔ ث
    if ((a == 0x0635 && b == 0x062B) || (a == 0x062B && b == 0x0635)) return 0.40; // ص ↔ ث
    if ((a == 0x0630 && b == 0x0632) || (a == 0x0632 && b == 0x0630)) return 0.30; // ذ ↔ ز
    if ((a == 0x0630 && b == 0x0638) || (a == 0x0638 && b == 0x0630)) return 0.30; // ذ ↔ ظ
    if ((a == 0x0632 && b == 0x0638) || (a == 0x0638 && b == 0x0632)) return 0.35; // ز ↔ ظ
    if ((a == 0x062F && b == 0x0636) || (a == 0x0636 && b == 0x062F)) return 0.30; // د ↔ ض
    if ((a == 0x0642 && b == 0x0643) || (a == 0x0643 && b == 0x0642)) return 0.35; // ق ↔ ك
    if ((a == 0x062D && b == 0x0647) || (a == 0x0647 && b == 0x062D)) return 0.35; // ح ↔ ه
    if ((a == 0x0646 && b == 0x0645) || (a == 0x0645 && b == 0x0646)) return 0.35; // ن ↔ م (Iqlab)
    return 1.0;
  }

  /// Insertion/deletion cost for a single consonant.
  /// Lower for ن (Idgham/Tanwin), ل (Al assimilation), و/ي (madd glides).
  static double _indelCost(int c) {
    if (c == 0x0646) return 0.40; // ن (Idgham / Tanwin)
    if (c == 0x0644) return 0.45; // ل (sun/moon assimilation)
    if (c == 0x0648 || c == 0x064A) return 0.55; // و / ي (shortened madd)
    return 1.0;
  }

  /// Semi-global local alignment of [core] inside [tail].
  /// Returns `(endOffsetInTail, normalizedCost)` or `null` if no match within [maxNormCost].
  /// Crucially returns the exact matched end offset so words recited AFTER [core]
  /// in [tail] are NEVER discarded.
  static WordAlignHit? alignWordInTail(
    String core,
    String tail, {
    required double maxNormCost,
  }) {
    final m = core.length;
    final n = tail.length;
    if (m == 0 || n == 0) return null;

    // Fast path: exact substring match
    final exactPos = tail.indexOf(core);
    if (exactPos != -1) {
      return WordAlignHit(exactPos + m, 0.0);
    }

    // Do not fuzzy-match tiny 1-2 letter words (too many false positives)
    if (m < 3 || n < 2) return null;

    // Cap search horizon to keep O(m * n) tiny (< 0.1 ms)
    final searchN = math.min(n, 48);

    // Semi-global DP: dp[i][j] = min cost to align core[0..i-1] ending at tail[j-1]
    // Free leading gap in tail: dp[0][j] = 0 for all j
    var prev = List<double>.filled(searchN + 1, 0.0);
    var curr = List<double>.filled(searchN + 1, 0.0);

    for (int i = 1; i <= m; i++) {
      final ca = core.codeUnitAt(i - 1);
      curr[0] = prev[0] + _indelCost(ca);
      for (int j = 1; j <= searchN; j++) {
        final cb = tail.codeUnitAt(j - 1);
        final sub = prev[j - 1] + _subCost(ca, cb);
        final del = prev[j] + _indelCost(ca); // char in core missing in spoken tail
        final ins = curr[j - 1] + _indelCost(cb); // extra char in spoken tail
        var best = sub;
        if (del < best) best = del;
        if (ins < best) best = ins;
        curr[j] = best;
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }

    // Find earliest best ending position j in [1..searchN]
    double bestCost = double.infinity;
    int bestEnd = -1;
    for (int j = 1; j <= searchN; j++) {
      if (prev[j] < bestCost - 1e-6) {
        bestCost = prev[j];
        bestEnd = j;
      }
    }

    final normCost = bestCost / m;
    if (bestEnd > 0 && normCost <= maxNormCost) {
      return WordAlignHit(bestEnd, normCost);
    }
    return null;
  }

  /// Advances word tracker greedily across [wordCores] given cumulative [fullSkel].
  static TrackerStepResult advanceTracker({
    required String fullSkel,
    required List<String> wordCores,
    required List<bool> isEndMarker,
    required int currentTrackedIndex,
    required int currentConsumedLen,
  }) {
    if (wordCores.isEmpty || fullSkel.length <= currentConsumedLen + 1) {
      return TrackerStepResult(currentTrackedIndex, currentConsumedLen);
    }

    int curMatch = currentTrackedIndex;
    int curConsumed = currentConsumedLen;

    while (curMatch + 1 < wordCores.length) {
      final tailStart = curConsumed.clamp(0, fullSkel.length);
      final tail = fullSkel.substring(tailStart);
      if (tail.length < 2) break;

      final winStart = (curMatch + 1).clamp(0, wordCores.length);
      final winEnd = (curMatch < 0)
          ? wordCores.length
          : (curMatch + 11).clamp(0, wordCores.length);

      int foundIdx = -1;
      int nextConsumed = curConsumed;
      double bestScore = double.infinity;

      // Scan lookahead window; prefer the exact next word, but recover cleanly if 1+ words missed
      for (int i = winStart; i < winEnd; i++) {
        if (isEndMarker[i]) continue;
        final core = wordCores[i];
        if (core.isEmpty) continue;

        final isNext = (curMatch < 0) || (i == winStart);
        // Never skip ahead past unrecited words on a tiny 1-2 letter word (له / في / من)
        if (!isNext && core.length < 3) continue;

        final maxCost = isNext
            ? (core.length >= 4 ? 0.34 : 0.25)
            : (core.length >= 4 ? 0.22 : 0.0);

        final hit = alignWordInTail(core, tail, maxNormCost: maxCost);
        if (hit != null) {
          // Small distance penalty so earlier words win ties over later words
          final skipPenalty = (curMatch < 0) ? 0.0 : (i - winStart) * 0.06;
          final combined = hit.normCost + skipPenalty;
          if (combined < bestScore) {
            bestScore = combined;
            foundIdx = i;
            nextConsumed = tailStart + hit.endOffset;
            // Exact match on the immediate next word -> take it immediately
            if (isNext && hit.normCost == 0.0) break;
          }
        }
      }

      if (foundIdx == -1) {
        // Prevent permanent stall if tail grows huge with unmatchable noise
        if (tail.length > 65) {
          curConsumed = fullSkel.length - 35;
        }
        break;
      }

      curMatch = foundIdx;
      curConsumed = nextConsumed;
      if (curConsumed >= fullSkel.length) break;
    }

    return TrackerStepResult(curMatch, curConsumed);
  }

  /// Trigram recall of [query] inside [target] (used for full-Quran verse search).
  static double trigramScore(String query, String target) {
    if (query.length < 3 || target.length < 3) {
      return target.contains(query) ? 1.0 : 0.0;
    }
    int hits = 0;
    final total = query.length - 2;
    for (int i = 0; i < total; i++) {
      if (target.contains(query.substring(i, i + 3))) {
        hits++;
      }
    }
    return hits / total;
  }
}
