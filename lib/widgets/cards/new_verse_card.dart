import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../../models/translation.dart';
import '../../models/verse_model.dart';
import '../../providers/quran_provider.dart';
import '../../services/qcf_page_service.dart';
import '../pop_up/verse_pop_up_menu.dart';

class VerseCard extends StatelessWidget {
  const VerseCard({
    Key? key,
    required this.verseModel,
    required this.verseTranslations,
    required this.arabicFontFamily,
    required this.translationFontFamily,
    required this.textScaleFactor,
    required this.playFunction,
    required this.favoriteFunction,
    required this.bookmarkFunction,
    required this.shareFunction,
    this.isPlaying = false,
    this.isFavorite = false,
    this.isBookmark = false,
    required this.readOptions,
    required this.selectedVerseKey,
    required this.changeSelectedVerseKey,
  }) : super(key: key);

  final VerseModel verseModel;
  final EReadOptions readOptions;
  final List<VerseTranslation> verseTranslations;
  final String? arabicFontFamily;
  final String? translationFontFamily;
  final double textScaleFactor;
  final bool isPlaying;
  final bool isFavorite;
  final bool isBookmark;
  final Function(VerseModel verseModel, bool isPlaying) playFunction;
  final Function(VerseModel verseModel, bool isFavorite) favoriteFunction;
  final Function(
    EBookMarkType bookMarkType,
    VerseModel verseModel,
    bool isBookmark,
  ) bookmarkFunction;
  final Function(VerseModel) shareFunction;
  final String? selectedVerseKey;
  final Function(String? selectedVerseKey) changeSelectedVerseKey;

  @override
  Widget build(BuildContext context) {
    final globalKey = GlobalKey();
    final pageTheme = context.watch<QuranProvider>().surahDetailsPageThemeColor;
    final isHighlighted =
        selectedVerseKey == verseModel.verseKey || isPlaying;

    return VersePopUpMenu(
      globalKey: globalKey,
      verseModel: verseModel,
      isPlaying: isPlaying,
      playFunction: playFunction,
      isFavorite: isFavorite,
      favoriteFunction: favoriteFunction,
      isBookmark: isBookmark,
      bookmarkFunction: bookmarkFunction,
      shareFunction: shareFunction,
      changeSelectedVerseKey: changeSelectedVerseKey,
      child: Container(
        key: globalKey,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        decoration: BoxDecoration(
          color: isHighlighted
              ? pageTheme.switchBackgroundColor.withOpacity(0.8)
              : Colors.transparent,
          borderRadius: isHighlighted ? BorderRadius.circular(12) : null,
          border: isHighlighted
              ? null
              : Border(
                  bottom: BorderSide(
                    color: pageTheme.transparentVectorColor.withOpacity(0.55),
                    width: 0.6,
                  ),
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: pageTheme.switchBackgroundColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    verseModel.verseKey ?? '${verseModel.verseNumber ?? ""}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: pageTheme.transparentTextColor,
                    ),
                  ),
                ),
              ],
            ),
            if (readOptions != EReadOptions.translation) ...[
              const SizedBox(height: 14),
              _buildArabicVerse(pageTheme.textColor),
            ],
            if (readOptions != EReadOptions.surah &&
                verseTranslations.isNotEmpty) ...[
              const SizedBox(height: 14),
              ...verseTranslations.map((t) {
                final cleanText =
                    Utils.parseHtmlQuranTranslation(t.text ?? '').trim();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    cleanText,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontFamily: translationFontFamily,
                      fontSize: 15,
                      height: 1.6,
                      fontWeight: FontWeight.w400,
                      color: pageTheme.textColor.withOpacity(0.82),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildArabicVerse(Color inkColor) {
    final pageNum = verseModel.pageNumber;
    final verseKey = verseModel.verseKey ?? '';

    if (pageNum == null || verseKey.isEmpty) {
      return _fallbackArabicText(inkColor);
    }

    return FutureBuilder<QcfPageData>(
      future: QcfPageService.loadPage(pageNum),
      builder: (context, snapshot) {
        final words = snapshot.data?.verseWords[verseKey];
        if (snapshot.hasData && words != null && words.isNotEmpty) {
          final fontFamily = snapshot.data!.fontFamily;
          return Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              direction: Axis.horizontal,
              textDirection: TextDirection.rtl,
              alignment: WrapAlignment.start,
              spacing: 4.5,
              runSpacing: 6,
              children: words
                  .map(
                    (w) => Text(
                      w,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 25 * textScaleFactor.clamp(0.85, 1.35),
                        height: 1.55,
                        color: inkColor,
                      ),
                    ),
                  )
                  .toList(),
            ),
          );
        }
        return _fallbackArabicText(inkColor);
      },
    );
  }

  Widget _fallbackArabicText(Color inkColor) {
    return Text(
      '${(verseModel.text ?? '').trim()} \u06DD${Utils.getArabicVerseNo((verseModel.verseNumber ?? '').toString()).trim()}',
      textAlign: TextAlign.right,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: Fonts.amiriQuran,
        fontSize: 24 * textScaleFactor.clamp(0.85, 1.35),
        height: 2.0,
        color: inkColor,
      ),
    );
  }
}
