import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/enums.dart';
import '../database/local_db.dart';
import '../models/reading_settings_model.dart';
import '../providers/quran_provider.dart';
import '../providers/surah_details_provider.dart';
import '../screens/surah_details/surah_details_screen.dart';

class SurahDetailNavigationManager {
  SurahDetailNavigationManager._();

  /// Navigation to a specific surah & ayah in Translation Mode
  static Future<void> goToTranslation(
    BuildContext context,
    int surahId, {
    int verseId = 1,
  }) async {
    await _goToSurahDetail(
      context,
      ReadingSettingsModel(
        surahDetailScreenMode: ESurahDetailScreenMode.surah,
        surahId: surahId,
        verseId: verseId,
      ),
      quranType: EQuranType.translation,
    );
  }

  /// Navigation to the surah details from surah list
  static Future<void> goToSurah(
    BuildContext context,
    int surahId, {
    int verseId = 1,
  }) async {
    await _goToSurahDetail(
      context,
      ReadingSettingsModel(
        surahDetailScreenMode: ESurahDetailScreenMode.surah,
        surahId: surahId,
        verseId: verseId,
      ),
    );
  }

  /// Navigation to the surah details from juz list
  static Future<void> goToJuz(BuildContext context, int juzId) async {
    await _goToSurahDetail(
      context,
      ReadingSettingsModel(
        surahDetailScreenMode: ESurahDetailScreenMode.juz,
        juzId: juzId,
      ),
    );
  }

  /// Navigation to a specific Mushaf page (resolves real surahId so top bar is never wrong)
  static Future<void> goToMushaf(
    BuildContext context,
    int pageNumber, {
    int? surahId,
    bool isKhatmSession = false,
  }) async {
    final quran = context.read<QuranProvider>();
    final resolvedSurahId = surahId ?? quran.surahIdForPage(pageNumber);
    await _goToSurahDetail(
      context,
      ReadingSettingsModel(
        surahDetailScreenMode: ESurahDetailScreenMode.surah,
        surahId: resolvedSurahId,
        mushafPageNumber: pageNumber.clamp(1, 604),
        isKhatmSession: isKhatmSession,
      ),
      quranType: EQuranType.reading,
    );
  }

  /// Dedicated Khatm entry point: advancing pages auto-updates Khatm position
  static Future<void> goToKhatm(BuildContext context, int pageNumber) async {
    await goToMushaf(
      context,
      pageNumber,
      isKhatmSession: true,
    );
  }

  /// Navigation to the surah details
  static Future<void> _goToSurahDetail(
    BuildContext context,
    ReadingSettingsModel readingModel, {
    EQuranType quranType = EQuranType.reading,
  }) async {
    LocalDb.setLastTabIndex(0);
    LocalDb.setLastRoute({
      'type': 'surah',
      'surahId': readingModel.surahId,
      'page': readingModel.mushafPageNumber,
      'verseId': readingModel.verseId,
      'quranType': quranType.index,
      'isKhatm': readingModel.isKhatmSession,
    });
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) =>
              SurahDetailsProvider(context, readingModel, quranType),
          child: const SurahDetailsScreen(),
        ),
      ),
    );
    LocalDb.setLastRoute(null);
  }
}
