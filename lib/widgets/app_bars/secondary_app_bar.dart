import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';
import 'package:the_open_quran/widgets/bottom_sheets/surah_detail_settings_bottom_sheet.dart';

import '../../providers/quran_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/surah_details_provider.dart';
import '../../screens/search_result_screen.dart';
import '../animation/fade_indexed_stack.dart';
import '../buttons/juz_surah_search_toggle_button.dart';
import '../lists/juz_list.dart';
import '../lists/surah_list.dart';

class SecondaryAppBar extends StatelessWidget implements PreferredSizeWidget {
  @override
  final Size preferredSize;
  final String title;
  final String subTitle;
  final List<Widget>? actions;
  final Widget? leading;
  final bool isBookmarked;
  final bool isActiveSoundIcon;
  final Function(bool) onTapBookmark;
  final Function(bool isPlaying) onTapSound;
  final double? bottomHeight;
  final double? elevation;

  const SecondaryAppBar({
    Key? key,
    required this.title,
    required this.subTitle,
    this.actions,
    this.leading,
    this.isBookmarked = false,
    this.isActiveSoundIcon = false,
    this.bottomHeight,
    this.elevation,
    required this.onTapBookmark,
    required this.onTapSound,
  })  : preferredSize = const Size.fromHeight(48.0),
        super(key: key);

  @override
  Widget build(BuildContext context) {
    final pageTheme = context.watch<QuranProvider>().surahDetailsPageThemeColor;
    final isTranslation =
        context.watch<QuranProvider>().localSetting.quranType == EQuranType.translation;
    return AppBar(
      toolbarHeight: 48,
      backgroundColor: pageTheme.backgroundColor,
      foregroundColor: pageTheme.textColor,
      centerTitle: true,
      titleSpacing: 0,
      title: buildAppBarTitle(context, pageTheme.textColor, pageTheme.switchBackgroundColor),
      leading: buildBackIconButton(context, pageTheme.textColor),
      actions: [
        IconButton(
          tooltip: isBookmarked ? 'Remove page bookmark' : 'Bookmark page',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
          onPressed: () => onTapBookmark(isBookmarked),
          icon: Icon(
            isBookmarked
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded,
            size: 19,
            color: pageTheme.textColor,
          ),
        ),
        IconButton(
          tooltip: isTranslation ? 'Reading mode' : 'Translation mode',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
          onPressed: () {
            context.read<SurahDetailsProvider>().changeQuranType(isTranslation ? 1 : 0);
          },
          icon: Icon(
            isTranslation ? Icons.menu_book_outlined : Icons.translate_rounded,
            size: 19,
            color: pageTheme.textColor,
          ),
        ),
        buildSettingsButton(context, pageTheme.textColor),
        const SizedBox(width: 6),
      ],
      automaticallyImplyLeading: false,
    );
  }

  /// Settings button
  IconButton buildSettingsButton(BuildContext context, Color iconColor) {
    return IconButton(
      tooltip: 'Settings',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      onPressed: () {
        final details = context.read<SurahDetailsProvider>();
        SurahDetailSettingsBottomSheet.show(
          context,
          currentPage: details.readingSettings.mushafPageNumber,
          onTapAudio: () => onTapSound(isActiveSoundIcon),
        );
      },
      icon: Icon(
        Icons.tune_rounded,
        size: 19,
        color: iconColor,
      ),
    );
  }

  /// Sound button
  IconButton buildSoundButton(Color iconColor) {
    return IconButton(
      onPressed: () => onTapSound(isActiveSoundIcon),
      icon: SvgPicture.asset(
        isActiveSoundIcon ? ImageConstants.soundIcon : ImageConstants.soundInactiveIcon,
        height: 20,
        color: iconColor,
      ),
    );
  }

  /// Bookmark button
  IconButton buildBookmarkButton(Color iconColor) {
    return IconButton(
      onPressed: () => onTapBookmark(isBookmarked),
      icon: SvgPicture.asset(
        isBookmarked ? ImageConstants.bookmarkActiveIcon : ImageConstants.bookmarkIcon,
        height: 20,
        color: iconColor,
      ),
    );
  }

  /// Surah and pages title
  GestureDetector buildAppBarTitle(BuildContext context, Color inkColor, Color pillBg) {
    return GestureDetector(
        onTap: () {
          showMaterialModalBottomSheet(
              context: context,
              builder: (_) => Consumer<SearchProvider>(builder: (context, _, child) {
                    return Container(
                      height: MediaQuery.of(context).size.height * 0.85,
                      padding: const EdgeInsets.only(top: kSizeL),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Container(
                              height: kSizeS * 1.5,
                              width: kSize3XL * 5,
                              decoration: BoxDecoration(
                                  color: context.theme.cardColor, borderRadius: BorderRadius.circular(kSizeXXL)),
                            ),
                            JuzSurahSearchToggleButton(
                              toggleSearchButtonIndex: context.watch<SearchProvider>().toggleSearchOptions.index,
                              onChanged: context.read<SearchProvider>().changeJuzOrSurahToggleOptionType,
                              onTapSearchButton: context.read<SearchProvider>().changeToggleSearchOptions,
                              toggleListType: context.watch<SearchProvider>().juzSurahToggleOptionType,
                            ),
                            FadeIndexedStack(
                              index: context.watch<SearchProvider>().toggleSearchOptions.index,
                              children: [
                                buildToggleSearchPages(context),
                                const SearchResultScreen(isHome: false),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(kSizeXL),
                ),
              ),
              backgroundColor: context.theme.primaryColor);
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: context.theme.textTheme.headlineMedium?.copyWith(color: inkColor),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: inkColor.withOpacity(0.6)),
          ],
        ));
  }

  /// Back navigation button
  IconButton buildBackIconButton(BuildContext context, Color iconColor) {
    return IconButton(
      padding: EdgeInsets.zero,
      onPressed: () {
        Navigator.of(context).pop();
      },
      icon: SvgPicture.asset(ImageConstants.arrowBack, height: 18, color: iconColor),
    );
  }

  /// Juz/Translation and Search pages
  FadeIndexedStack buildToggleSearchPages(BuildContext context) {
    return FadeIndexedStack(
      index: context.watch<SearchProvider>().juzSurahToggleOptionType.index,
      children: [
        JuzList(
            changeListType: context.read<SearchProvider>().changeJuzListType,
            juzListType: context.watch<SearchProvider>().juzListType,
            onTapJuzCard: (juzId) {
              context.read<SearchProvider>().goToJuz(context, juzId, false);
            },
            onTapSurahCard: (surahId) {
              context.read<SearchProvider>().goToSurah(context, surahId, false);
            }),
        SurahList(onTap: (surahId) {
          context.read<SearchProvider>().goToSurah(context, surahId, false);
        }),
      ],
    );
  }
}
