import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../models/surah_model.dart';
import '../providers/quran_provider.dart';
import '../providers/search_provider.dart';
import '../widgets/cards/search_navigation_card.dart';
import '../widgets/cards/search_surah_card.dart';
import '../widgets/no_item_widget.dart';

class SearchResultScreen extends StatelessWidget {
  const SearchResultScreen({Key? key, required this.isHome}) : super(key: key);

  final bool isHome;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final surface = isDark ? AppColors.black2 : AppColors.beigeSurface;
    final border = isDark ? Colors.white10 : AppColors.beigeBorder;

    return Consumer<SearchProvider>(builder: (context, searchProvider, child) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(kSizeL, 0, kSizeL, kSizeXL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Clean small Surah | Ayah search mode toggle
            Row(
              children: [
                _modePill(
                  label: 'Surah',
                  active: searchProvider.searchModeIndex == 0,
                  ink: ink,
                  muted: muted,
                  surface: surface,
                  border: border,
                  onTap: () => searchProvider.setSearchMode(0),
                ),
                const SizedBox(width: 8),
                _modePill(
                  label: 'Ayah',
                  active: searchProvider.searchModeIndex == 1,
                  ink: ink,
                  muted: muted,
                  surface: surface,
                  border: border,
                  onTap: () => searchProvider.setSearchMode(1),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (searchProvider.directVerseJump != null) ...[
              _buildDirectVerseJump(
                context,
                searchProvider,
                ink,
                muted,
                surface,
                border,
              ),
              const SizedBox(height: 10),
            ],

            if (searchProvider.isSearchResultEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 80.0),
                child: NoItemWidget(
                  text: context.translate.noResultsFound,
                  icon: SvgPicture.asset(
                    ImageConstants.searchIcon,
                    width: 40,
                    height: 48,
                    colorFilter: ColorFilter.mode(muted, BlendMode.srcIn),
                  ),
                ),
              )
            else if (searchProvider.searchModeIndex == 0) ...[
              if (searchProvider.filterJuzNumber != null ||
                  searchProvider.filterPageNumber != null)
                buildJuzAndPageSearchResult(
                  context,
                  searchProvider.filterPageNumber,
                  searchProvider.filterJuzNumber,
                ),
              buildSurahSearchResult(searchProvider.filteredSurahSearch),
            ] else ...[
              if (searchProvider.query.length < 2 &&
                  searchProvider.directVerseJump == null)
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Center(
                    child: Text(
                      'Type Arabic or English words (e.g. "light", "الله", or "2:255")',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ),
                )
              else
                _buildAyahHits(
                  context,
                  searchProvider.filteredAyahHits,
                  ink,
                  muted,
                  border,
                ),
            ],
            const SizedBox(height: kSizeXXL),
          ],
        ),
      );
    });
  }

  Widget _modePill({
    required String label,
    required bool active,
    required Color ink,
    required Color muted,
    required Color surface,
    required Color border,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      hoverColor: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: active ? surface : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? ink.withOpacity(0.28) : border,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? ink : muted,
          ),
        ),
      ),
    );
  }

  Widget _buildDirectVerseJump(
    BuildContext context,
    SearchProvider searchProvider,
    Color ink,
    Color muted,
    Color surface,
    Color border,
  ) {
    final v = searchProvider.directVerseJump!;
    final quran = context.read<QuranProvider>();
    final sName =
        quran.surahNameForPage(v.pageNumber ?? 1, surahId: v.surahId);
    return InkWell(
      onTap: () => searchProvider.goToMushaf(
        context,
        v.pageNumber ?? 1,
        isHome,
        surahId: v.surahId,
      ),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border, width: 0.8),
        ),
        child: Row(
          children: [
            Text(
              '${v.surahId}:${v.verseNumber}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$sName · p.${v.pageNumber ?? 1}',
                style: TextStyle(fontSize: 13.5, color: muted),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 13, color: muted),
          ],
        ),
      ),
    );
  }

  Widget _buildAyahHits(
    BuildContext context,
    List<AyahSearchHit> hits,
    Color ink,
    Color muted,
    Color border,
  ) {
    return ListView.separated(
      itemCount: hits.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      separatorBuilder: (_, __) =>
          Divider(height: 1, thickness: 0.7, color: border),
      itemBuilder: (context, index) {
        final hit = hits[index];
        final v = hit.verse;
        return InkWell(
          onTap: () => context.read<SearchProvider>().goToMushaf(
                context,
                v.pageNumber ?? 1,
                isHome,
                surahId: v.surahId,
              ),
          hoverColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      '${v.surahId}:${v.verseNumber} · ${hit.surahName}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'p.${v.pageNumber ?? 1}',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
                if ((v.text ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    v.text!,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: Fonts.scheherazade,
                      fontSize: 20,
                      height: 1.65,
                      color: ink,
                    ),
                  ),
                ],
                if (hit.translation.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    hit.translation,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  ListView buildSurahSearchResult(List<SurahModel> searchSurahResult) {
    return ListView.separated(
      itemCount: searchSurahResult.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 0),
      itemBuilder: (context, index) => SearchSurahCard(
        surahModel: searchSurahResult[index],
        onTap: () {
          context
              .read<SearchProvider>()
              .goToSurah(context, searchSurahResult[index].id!, isHome);
        },
      ),
      separatorBuilder: (context, index) => const SizedBox(height: 8),
    );
  }

  ListView buildJuzAndPageSearchResult(
      BuildContext context, int? pageNumber, int? juzNumber) {
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        Visibility(
          visible: juzNumber != null,
          child: SearchNavigationCard(
            title: context.translate.juz,
            titleNumber: "${context.translate.juz} $juzNumber",
            onTap: () {
              context
                  .read<SearchProvider>()
                  .goToJuz(context, juzNumber ?? 1, isHome);
            },
          ),
        ),
        Visibility(
          visible: pageNumber != null,
          child: SearchNavigationCard(
            title: context.translate.page,
            titleNumber: "${context.translate.page} $pageNumber",
            onTap: () {
              context
                  .read<SearchProvider>()
                  .goToMushaf(context, pageNumber ?? 1, isHome);
            },
          ),
        ),
      ],
    );
  }
}
