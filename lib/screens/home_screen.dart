import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';
import 'package:the_open_quran/screens/search_result_screen.dart';

import '../managers/surah_detail_navigation_manager.dart';
import '../providers/home_provider.dart';
import '../providers/quran_provider.dart';
import '../providers/search_provider.dart';
import '../widgets/animation/fade_indexed_stack.dart';
import '../widgets/app_bars/primary_app_bar.dart';
import '../widgets/buttons/juz_surah_search_toggle_button.dart';
import '../widgets/lists/juz_list.dart';
import '../widgets/lists/surah_list.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: Utils.unFocus,
      child: Scaffold(
        appBar: const PrimaryAppBar(
          title: 'Nūn',
        ),
        body: SingleChildScrollView(
          child: Column(
            children: [
              buildKhatmAndRecents(context),
              JuzSurahSearchToggleButton(
                toggleSearchButtonIndex:
                    context.read<SearchProvider>().toggleSearchOptions.index,
                onChanged: context
                    .watch<HomeProvider>()
                    .changeJuzOrSurahToggleOptionType,
                onTapSearchButton:
                    context.read<SearchProvider>().changeToggleSearchOptions,
                toggleListType:
                    context.watch<HomeProvider>().juzSurahToggleOptionType,
              ),
              FadeIndexedStack(
                index:
                    context.watch<SearchProvider>().toggleSearchOptions.index,
                children: [
                  buildToggleSearchPages(context),
                  const SearchResultScreen(isHome: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Juz/Surah pages
  FadeIndexedStack buildToggleSearchPages(BuildContext context) {
    return FadeIndexedStack(
      index: context.watch<HomeProvider>().juzSurahToggleOptionType.index,
      children: [
        JuzList(
          changeListType: context.read<HomeProvider>().changeJuzListType,
          juzListType: context.watch<HomeProvider>().juzListType,
          onTapJuzCard: (juzId) {
            context.read<SearchProvider>().goToJuz(context, juzId, true);
          },
          onTapSurahCard: (surahId) {
            context.read<SearchProvider>().goToSurah(context, surahId, true);
          },
        ),
        SurahList(onTap: (surahId) {
          context.read<SearchProvider>().goToSurah(context, surahId, true);
        }),
      ],
    );
  }

  Future<void> _showEditKhatmDialog(BuildContext context, int currentPage) async {
    final controller = TextEditingController(text: '$currentPage');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.black3 : AppColors.beigeSurface,
        title: Text('Khatm page', style: TextStyle(fontSize: 16, color: ink)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          style: TextStyle(color: ink),
          decoration: InputDecoration(
            hintText: 'Page 1 – 604',
            hintStyle: TextStyle(color: muted),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              context.read<QuranProvider>().setKhatmPage(1);
              Navigator.pop(ctx);
            },
            child: Text('Reset (p.1)', style: TextStyle(color: muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: muted)),
          ),
          TextButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null) {
                context.read<QuranProvider>().setKhatmPage(parsed);
              }
              Navigator.pop(ctx);
            },
            child: Text('Save', style: TextStyle(color: ink)),
          ),
        ],
      ),
    );
  }

  /// Dedicated Khatm tracker + 1 compact Recent on a single 34px row
  Widget buildKhatmAndRecents(BuildContext context) {
    final quran = context.watch<QuranProvider>();
    final khatmPage = quran.khatmPage;
    final khatmArabic = quran.surahArabicNameForPage(khatmPage);
    final khatmProgress = (khatmPage / 604.0).clamp(0.0, 1.0);
    final recents = quran.recentPages;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.black2 : AppColors.beigeSurface;
    final borderColor = isDark ? Colors.white10 : AppColors.beigeBorder;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    final hasRecent = recents.isNotEmpty;
    final khatmBg = isDark ? AppColors.black3 : AppColors.beigeSurfaceAlt;
    final khatmBorder =
        isDark ? Colors.white24 : AppColors.beigeInk.withOpacity(0.14);
    final khatmFg = ink;
    final accent = isDark ? AppColors.accentDark : AppColors.accentLight;

    return Padding(
      padding: const EdgeInsets.fromLTRB(kSizeL, 4, kSizeL, 2),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            // Left half: subtle tonal Khatm pill (minimal icon + "Khatm" + aligned Arabic)
            Expanded(
              child: InkWell(
                onTap: () =>
                    SurahDetailNavigationManager.goToKhatm(context, khatmPage),
                onLongPress: () => _showEditKhatmDialog(context, khatmPage),
                hoverColor: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    children: [
                      Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: khatmBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: khatmBorder, width: 0.7),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.menu_book_outlined,
                              size: 15,
                              color: accent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Khatm',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: khatmFg,
                              ),
                            ),
                            const Spacer(),
                            if (khatmArabic.isNotEmpty)
                              Transform.translate(
                                offset: const Offset(0, -2),
                                child: Text(
                                  khatmArabic,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontFamily: Fonts.amiriQuran,
                                    fontSize: 15.5,
                                    height: 1.0,
                                    color: khatmFg.withOpacity(0.85),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: khatmProgress,
                          minHeight: 2,
                          backgroundColor: Colors.transparent,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            accent.withOpacity(0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Right half: 1 clean Recent pill
            if (hasRecent) ...[
              const SizedBox(width: 8),
              Expanded(
                child: _buildRecentChip(
                  context: context,
                  page: recents.first['p'] ?? 1,
                  surahId: recents.first['s'] ?? 1,
                  label:
                      '${quran.surahNameForPage(recents.first['p'] ?? 1, surahId: recents.first['s'])} · p.${recents.first['p'] ?? 1}',
                  bg: cardBg,
                  border: borderColor,
                  ink: ink,
                  muted: muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecentChip({
    required BuildContext context,
    required int page,
    required int surahId,
    required String label,
    required Color bg,
    required Color border,
    required Color ink,
    required Color muted,
  }) {
    return InkWell(
      onTap: () => SurahDetailNavigationManager.goToMushaf(
        context,
        page,
        surahId: surahId,
        isKhatmSession: false,
      ),
      hoverColor: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border, width: 0.7),
        ),
        child: Row(
          children: [
            Icon(Icons.history_rounded, size: 14, color: muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
