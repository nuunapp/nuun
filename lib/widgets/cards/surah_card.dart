import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:the_open_quran/constants/constants.dart';
import 'package:the_open_quran/database/local_db.dart';

import '../../models/surah_model.dart';

class SurahCard extends StatelessWidget {
  final SurahModel surahModel;
  final Function() onTap;

  const SurahCard({Key? key, required this.surahModel, required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white10 : AppColors.beigeBorder;

    return InkWell(
      onTap: onTap,
      hoverColor: Colors.transparent,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: borderColor, width: 0.7),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            buildSurahNumber(context),
            const SizedBox(width: 10),
            Expanded(child: buildSurahName(context)),
            const SizedBox(width: 8),
            buildArabicName(context),
          ],
        ),
      ),
    );
  }

  Widget buildSurahNumber(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 28,
      child: Text(
        surahModel.id.toString(),
        textAlign: TextAlign.left,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: isDark ? AppColors.grey3 : AppColors.beigeInkMuted,
        ),
      ),
    );
  }

  Widget buildSurahName(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.white : AppColors.beigeInk;
    String localCountryCode = LocalDb.getLocale?.languageCode ??
        (kIsWeb ? 'en' : Platform.localeName.split("_").first);
    return Text(
      localCountryCode == "tr"
          ? surahModel.nameTurkish.toString()
          : surahModel.nameSimple.toString(),
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.05,
        color: primaryColor,
      ),
    );
  }

  Widget buildArabicName(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Transform.translate(
      offset: const Offset(0, -2.5),
      child: Text(
        surahModel.nameArabic ?? "",
        textDirection: TextDirection.rtl,
        textHeightBehavior: const TextHeightBehavior(
          applyHeightToFirstAscent: false,
          applyHeightToLastDescent: false,
        ),
        style: TextStyle(
          fontFamily: Fonts.amiriQuran,
          fontSize: 16.5,
          height: 1.15,
          color: isDark ? AppColors.grey : AppColors.beigeInk.withOpacity(0.9),
        ),
      ),
    );
  }
}
