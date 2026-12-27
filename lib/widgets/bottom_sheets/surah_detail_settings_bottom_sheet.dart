import 'package:flutter/material.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../../providers/app_settings_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/quran_provider.dart';
import '../../providers/voice_provider.dart';

class SurahDetailSettingsBottomSheet extends StatelessWidget {
  final int? currentPage;
  final VoidCallback? onTapAudio;

  const SurahDetailSettingsBottomSheet({
    super.key,
    this.currentPage,
    this.onTapAudio,
  });

  static show(
    BuildContext context, {
    int? currentPage,
    VoidCallback? onTapAudio,
  }) {
    return showMaterialModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SurahDetailSettingsBottomSheet(
        currentPage: currentPage,
        onTapAudio: onTapAudio,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appSettings = context.watch<AppSettingsProvider>();
    final isDark = appSettings.appThemeMode == EThemeModes.dark;
    final sheetBg = isDark ? AppColors.black2 : AppColors.beigeBg;
    final cardBg = isDark ? AppColors.black3 : AppColors.beigeSurface;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final border = isDark ? Colors.white12 : AppColors.beigeBorder;

    final quran = context.watch<QuranProvider>();
    final voice = context.watch<VoiceProvider>();
    final isPlaying = context.watch<PlayerProvider>().player.playing;
    final isReading = quran.localSetting.quranType == EQuranType.reading;

    void toggleDarkMode() {
      final next = isDark ? EThemeModes.light : EThemeModes.dark;
      appSettings.changeAppTheme(next);
      quran.changeSurahDetailsPageTheme(next == EThemeModes.dark ? 3 : 0);
    }

    final double currentScale = isReading
        ? quran.mushafZoom
        : quran.localSetting.textScaleFactor.clamp(0.85, 1.8);

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: muted.withOpacity(0.32),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Group 1: Display (zoom + dark mode)
              _groupCard(
                bg: cardBg,
                border: border,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Text(
                              isReading ? 'Text zoom' : 'Text size',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: ink,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${currentScale.toStringAsFixed(1)}×',
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                            if ((isReading && currentScale > 1.01) ||
                                (!isReading &&
                                    (currentScale - 1.0).abs() > 0.05)) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () {
                                  if (isReading) {
                                    quran.setMushafZoom(1.0);
                                  } else {
                                    quran.changeFontSize(1.0);
                                  }
                                },
                                child: Text(
                                  'Reset',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: ink,
                            inactiveTrackColor: border,
                            thumbColor: ink,
                            overlayColor: ink.withOpacity(0.08),
                            trackHeight: 2.2,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7),
                          ),
                          child: Slider(
                            value: currentScale,
                            min: isReading ? 1.0 : 0.85,
                            max: isReading ? 2.2 : 1.8,
                            divisions: isReading ? 12 : 19,
                            onChanged: (v) {
                              if (isReading) {
                                quran.setMushafZoom(v);
                              } else {
                                quran.changeFontSize(v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: border, height: 1, indent: 14, endIndent: 14),
                  _tile(
                    icon: isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    title: 'Dark mode',
                    ink: ink,
                    muted: muted,
                    onTap: toggleDarkMode,
                    trailing: IgnorePointer(
                      child: Switch.adaptive(
                        value: isDark,
                        activeColor: ink,
                        onChanged: (_) {},
                      ),
                    ),
                  ),
                ],
              ),

              // Group 2: Voice (only when Voice model is downloaded & enabled)
              if (isReading && voice.isVoiceReady) ...[
                const SizedBox(height: 12),
                _groupCard(
                  bg: cardBg,
                  border: border,
                  children: [
                    _tile(
                      icon: voice.readerFollowEnabled
                          ? Icons.mic_rounded
                          : Icons.mic_none_rounded,
                      title: 'Word tracker',
                      subtitle: 'Follows recitation & auto-turns pages',
                      ink: ink,
                      muted: muted,
                      onTap: () => voice
                          .setReaderFollowEnabled(!voice.readerFollowEnabled),
                      trailing: IgnorePointer(
                        child: Switch.adaptive(
                          value: voice.readerFollowEnabled,
                          activeColor: ink,
                          onChanged: (_) {},
                        ),
                      ),
                    ),
                    Divider(
                        color: border, height: 1, indent: 14, endIndent: 14),
                    _tile(
                      icon: voice.hifzRevealEnabled
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      title: 'Hide next words',
                      subtitle: 'Long-press any word to jump tracker',
                      ink: ink,
                      muted: muted,
                      onTap: () =>
                          voice.setHifzRevealEnabled(!voice.hifzRevealEnabled),
                      trailing: IgnorePointer(
                        child: Switch.adaptive(
                          value: voice.hifzRevealEnabled,
                          activeColor: ink,
                          onChanged: (_) {},
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              // Group 3: Reading (Audio + Khatm)
              if (onTapAudio != null || currentPage != null) ...[
                const SizedBox(height: 12),
                _groupCard(
                  bg: cardBg,
                  border: border,
                  children: [
                    if (onTapAudio != null)
                      _tile(
                        icon: isPlaying
                            ? Icons.pause_circle_outline_rounded
                            : Icons.play_circle_outline_rounded,
                        title: isPlaying ? 'Pause recitation' : 'Play recitation',
                        subtitle: 'Sheikh Muhammad Ayyub',
                        ink: ink,
                        muted: muted,
                        onTap: () {
                          Navigator.pop(context);
                          onTapAudio!();
                        },
                        trailing: Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 19,
                          color: ink,
                        ),
                      ),
                    if (onTapAudio != null && currentPage != null)
                      Divider(
                          color: border, height: 1, indent: 14, endIndent: 14),
                    if (currentPage != null)
                      _tile(
                        icon: quran.khatmPage == currentPage
                            ? Icons.check_circle_outline_rounded
                            : Icons.menu_book_outlined,
                        title: quran.khatmPage == currentPage
                            ? 'Khatm is on this page'
                            : 'Set p.$currentPage as Khatm',
                        subtitle: 'Khatm · ${quran.khatmPage} / 604',
                        ink: ink,
                        muted: muted,
                        onTap: () => quran.setKhatmPage(currentPage!),
                        trailing: quran.khatmPage != currentPage
                            ? Text(
                                'Set',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: ink,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _groupCard({
    required Color bg,
    required Color border,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 0.7),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    String? subtitle,
    required Color ink,
    required Color muted,
    required VoidCallback onTap,
    required Widget trailing,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 19, color: muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}
