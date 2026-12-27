import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';
import 'package:the_open_quran/providers/quran_provider.dart';
import 'package:the_open_quran/providers/surah_details_provider.dart';

class ReadingPageBottomBar extends StatelessWidget {
  const ReadingPageBottomBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final pageTheme = context.watch<QuranProvider>().surahDetailsPageThemeColor;
    final surahId =
        context.watch<SurahDetailsProvider>().readingSettings.surahId;
    final textStyle = context.theme.textTheme.bodySmall?.copyWith(
      color: pageTheme.textColor,
      fontWeight: FontWeight.w500,
    );
    final buttonDecoration = BoxDecoration(
      color: pageTheme.switchSelectColor,
      borderRadius: BorderRadius.circular(10),
    );

    return Container(
      margin: const EdgeInsets.symmetric(vertical: kSizeXL),
      height: 48,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: pageTheme.switchBackgroundColor,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          buildBottomBarButtons(
            Text(
              surahId > 1 ? context.translate.previousSurah : "",
              textAlign: TextAlign.center,
              style: textStyle,
            ),
            context.read<SurahDetailsProvider>().previousButtonOnTap,
            surahId > 1 ? buttonDecoration : const BoxDecoration(),
          ),
          buildBottomBarButtons(
            Text(
              "Top of Surah",
              textAlign: TextAlign.center,
              style: textStyle,
            ),
            context.read<SurahDetailsProvider>().beggingOfSurahButtonOnTap,
            buttonDecoration,
          ),
          buildBottomBarButtons(
            Text(
              surahId < 114 ? context.translate.nextSurah : "",
              textAlign: TextAlign.center,
              style: textStyle,
            ),
            context.read<SurahDetailsProvider>().nextButtonOnTap,
            surahId < 114 ? buttonDecoration : const BoxDecoration(),
          ),
        ],
      ),
    );
  }

  Widget buildBottomBarButtons(
      Widget child, Function() onTap, BoxDecoration decoration) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 3),
        alignment: Alignment.center,
        width: 96,
        height: double.infinity,
        decoration: decoration,
        child: child,
      ),
    );
  }
}
