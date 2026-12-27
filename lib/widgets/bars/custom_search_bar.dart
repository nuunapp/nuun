import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../../managers/surah_detail_navigation_manager.dart';
import '../../models/verse_model.dart';
import '../../providers/quran_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/voice_provider.dart';

/// Custom search bar (with optional Recite-to-Meaning mic when Voice is enabled)
class CustomSearchBar extends StatefulWidget {
  const CustomSearchBar({Key? key}) : super(key: key);

  @override
  State<CustomSearchBar> createState() => _CustomSearchBarState();
}

class _IndexedVerse {
  final VerseModel verse;
  final String surahName;
  final String skel;
  const _IndexedVerse(this.verse, this.surahName, this.skel);
}

class _CustomSearchBarState extends State<CustomSearchBar> {
  static List<_IndexedVerse>? _cachedVerseIndex;

  bool _reciting = false;
  String _latestSpoken = '';
  Timer? _silenceTimer;
  Timer? _maxTimer;

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _maxTimer?.cancel();
    super.dispose();
  }

  Future<void> _finishRecite(BuildContext context) async {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _maxTimer?.cancel();
    _maxTimer = null;

    final spoken = _latestSpoken;
    _latestSpoken = '';
    await context.read<VoiceProvider>().stopListening();
    if (!mounted) return;
    setState(() => _reciting = false);

    final skel = VoiceProvider.normalizeSkeleton(spoken);
    if (skel.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No recitation heard — try speaking closer'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    _showBestAyahMeaning(context, skel);
  }

  Future<void> _onTapRecite(BuildContext context) async {
    final voice = context.read<VoiceProvider>();
    if (_reciting) {
      // Manual tap finishes immediately and matches everything recited so far
      await _finishRecite(context);
      return;
    }

    _latestSpoken = '';
    setState(() => _reciting = true);

    final started = await voice.startListening(
      singleShot: false,
      onText: (cumulativeSpoken, _) {
        if (!mounted || !_reciting) return;
        final trimmed = cumulativeSpoken.trim();
        if (trimmed.isEmpty || trimmed == _latestSpoken) return;
        _latestSpoken = trimmed;

        // Wait until user pauses for 1.3s after speaking (instead of cutting off mid-ayah)
        _silenceTimer?.cancel();
        _silenceTimer = Timer(const Duration(milliseconds: 1300), () {
          if (mounted && _reciting) {
            _finishRecite(context);
          }
        });
      },
    );

    if (!started && mounted) {
      setState(() => _reciting = false);
      final err = voice.lastError;
      if (err != null && err.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), duration: const Duration(seconds: 3)),
        );
      }
      return;
    }

    // Safety cap: auto-finish after 10s if continuous background noise prevents silence
    _maxTimer?.cancel();
    _maxTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _reciting) {
        _finishRecite(context);
      }
    });
  }

  static List<_IndexedVerse> _ensureVerseIndex(QuranProvider quran) {
    final existing = _cachedVerseIndex;
    if (existing != null && existing.isNotEmpty) return existing;
    final list = <_IndexedVerse>[];
    for (final surah in quran.surahs) {
      final sName = surah.nameSimple ?? '';
      for (final v in surah.verses) {
        final raw = v.text ?? '';
        if (raw.isEmpty) continue;
        final skel = VoiceProvider.normalizeSkeleton(raw);
        if (skel.length >= 3) {
          list.add(_IndexedVerse(v, sName, skel));
        }
      }
    }
    if (list.isNotEmpty) {
      _cachedVerseIndex = list;
    }
    return list;
  }

  void _showBestAyahMeaning(BuildContext context, String spokenSkel) {
    final quran = context.read<QuranProvider>();
    final index = _ensureVerseIndex(quran);
    VerseModel? bestVerse;
    String bestSurah = '';
    double bestScore = 0.0;

    for (final entry in index) {
      final targetSkel = entry.skel;
      double score = VoiceProvider.trigramScore(spokenSkel, targetSkel);
      // Prefer exact substring matches & closer length matches (distinguishes A,B,C,D vs A,B,C)
      if (targetSkel.contains(spokenSkel)) {
        final lenRatio =
            (spokenSkel.length / targetSkel.length).clamp(0.0, 1.0);
        score = 1.0 + 0.35 * lenRatio;
      } else {
        // Symmetric overlap: also check how much of the verse was covered
        final rev = VoiceProvider.trigramScore(targetSkel, spokenSkel);
        score = 0.78 * score + 0.22 * rev;
      }

      if (score > bestScore) {
        bestScore = score;
        bestVerse = entry.verse;
        bestSurah = entry.surahName;
      }
    }

    if (bestVerse == null || bestScore < 0.28) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not match ayah — try reciting a few more words'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    final vid = bestVerse.id;
    String translation = '';
    if (vid != null) {
      final trs = quran.translationService.translationsOfVerse(vid);
      if (trs.isNotEmpty) translation = trs.first.text ?? '';
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.black3 : AppColors.beigeSurface;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final border = isDark ? Colors.white12 : AppColors.beigeBorder;

    final accent = isDark ? AppColors.accentDark : AppColors.accentLight;
    final matchedVerse = bestVerse;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: InkWell(
          onTap: () {
            Navigator.pop(sheetCtx);
            SurahDetailNavigationManager.goToTranslation(
              context,
              matchedVerse.surahId ?? 1,
              verseId: matchedVerse.verseNumber ?? 1,
            );
          },
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: muted.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '$bestSurah · ${matchedVerse.surahId}:${matchedVerse.verseNumber}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Open translation',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: accent,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  matchedVerse.text ?? '',
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: Fonts.scheherazade,
                    fontSize: 24,
                    height: 1.75,
                    color: ink,
                  ),
                ),
                if (translation.isNotEmpty) ...[
                  Divider(color: border.withOpacity(0.8), height: 22),
                  Text(
                    translation,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.55,
                      color: ink.withOpacity(0.9),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.black2 : AppColors.beigeSurface;
    final border = isDark ? Colors.white10 : AppColors.beigeBorder;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final hint = isDark ? AppColors.grey5 : AppColors.beigeInkMuted;
    final voiceReady = context.watch<VoiceProvider>().isVoiceReady;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kSizeL, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 0.8),
      ),
      width: double.infinity,
      height: 46,
      padding: const EdgeInsets.only(left: kSizeL, right: 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              onChanged: context.read<SearchProvider>().handleSearchSubmitted,
              onSubmitted: context.read<SearchProvider>().handleSearchSubmitted,
              controller: context.watch<SearchProvider>().textEditingController,
              focusNode: context.read<SearchProvider>().searchBarFocusNode,
              style: context.theme.textTheme.titleLarge?.copyWith(color: ink),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: _reciting
                    ? 'Listening… recite ayah'
                    : context.translate.searchSurahJuzOrPage,
                hintStyle:
                    context.theme.textTheme.titleLarge?.copyWith(color: hint),
              ),
              cursorColor: ink,
              textAlignVertical: TextAlignVertical.center,
            ),
          ),
          if (voiceReady)
            IconButton(
              tooltip: 'Recite to see meaning',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: () => _onTapRecite(context),
              icon: Icon(
                _reciting ? Icons.mic_rounded : Icons.mic_none_rounded,
                size: 19,
                color: _reciting ? AppColors.redOrange : hint,
              ),
            ),
          SizedBox(
            width: 36,
            height: 36,
            child: CancelIcon(color: hint),
          ),
        ],
      ),
    );
  }
}

/// Clear icon in search bar
class CancelIcon extends StatelessWidget {
  final Color color;

  const CancelIcon({Key? key, required this.color}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.read<SearchProvider>().clearSearchField(context),
      hoverColor: Colors.transparent,
      child: Center(
        child: SvgPicture.asset(
          ImageConstants.cancelIcon,
          height: 19,
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        ),
      ),
    );
  }
}
