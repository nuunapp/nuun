import 'package:flutter/cupertino.dart';

import '../constants/colors.dart';
import '../constants/enums.dart';
import '../database/local_db.dart';
import '../managers/translation_download_manager.dart';
import '../models/local_setting_model.dart';
import '../models/mushaf_backgrund_model.dart';
import '../models/surah_model.dart';
import '../models/translation.dart';
import '../models/verse_model.dart';
import '../services/asset_quran_service.dart';
import '../services/translation_service.dart';

class QuranProvider extends ChangeNotifier {
  /// Class Constructor
  QuranProvider() {
    getAllSurahs();
    getLocalSettingOfQuran();
    translationService = TranslationService();
  }

  late TranslationService translationService;

  /// List of surahs and verses
  List<SurahModel> surahs = [];

  /// Cached Juz -> Surahs lookup (computed once when surahs load)
  List<List<SurahModel>>? _cachedJuzList;

  /// Mushaf reading zoom scale (1.0 = exact 15-line Mushaf, >1.0 = centered reflow)
  double _mushafZoom = 1.0;

  double get mushafZoom => _mushafZoom;

  void setMushafZoom(double zoom) {
    double clamped = zoom.clamp(1.0, 2.2);
    if (clamped < 1.06) clamped = 1.0;
    if ((clamped - _mushafZoom).abs() < 0.001) return;
    _mushafZoom = clamped;
    LocalDb.setMushafZoom(clamped);
    notifyListeners();
  }

  /// Dedicated Khatm page (1..604) — separate from Recents
  int _khatmPage = 1;
  int get khatmPage => _khatmPage;

  void setKhatmPage(int page) {
    final clamped = page.clamp(1, 604);
    if (clamped == _khatmPage) return;
    _khatmPage = clamped;
    LocalDb.setKhatmPage(clamped);
    notifyListeners();
  }

  /// Clean 2-item Recents list: [{"p": page, "s": surahId}]
  List<Map<String, int>> _recentPages = [];
  List<Map<String, int>> get recentPages => _recentPages;

  void recordRecentPage(int page, int surahId) {
    final p = page.clamp(1, 604);
    final s = surahId.clamp(1, 114);
    _recentPages.removeWhere((e) => e['s'] == s);
    _recentPages.insert(0, {'p': p, 's': s});
    if (_recentPages.length > 2) {
      _recentPages = _recentPages.sublist(0, 2);
    }
    LocalDb.saveRecentPage(p, s);
    notifyListeners();
  }

  /// Resolve the primary surahId (1..114) that contains [pageNumber]
  int surahIdForPage(int pageNumber) {
    for (final surah in surahs) {
      if ((surah.startPage ?? 0) <= pageNumber &&
          (surah.endPage ?? 0) >= pageNumber) {
        return surah.id ?? 1;
      }
    }
    for (final surah in surahs) {
      for (final v in surah.verses) {
        if (v.pageNumber == pageNumber) return surah.id ?? 1;
      }
    }
    return 1;
  }

  /// Resolve the English surah name for [surahId] or [pageNumber]
  String surahNameForPage(int pageNumber, {int? surahId}) {
    final sid = (surahId != null && surahId >= 1 && surahId <= surahs.length)
        ? surahId
        : surahIdForPage(pageNumber);
    if (sid >= 1 && sid <= surahs.length) {
      return surahs[sid - 1].nameSimple ?? 'Page $pageNumber';
    }
    return 'Page $pageNumber';
  }

  /// Resolve the Arabic surah name for [surahId] or [pageNumber]
  String surahArabicNameForPage(int pageNumber, {int? surahId}) {
    final sid = (surahId != null && surahId >= 1 && surahId <= surahs.length)
        ? surahId
        : surahIdForPage(pageNumber);
    if (sid >= 1 && sid <= surahs.length) {
      return surahs[sid - 1].nameArabic ?? '';
    }
    return '';
  }

  /// Local Setting of Quran
  LocalSettingModel localSetting = LocalSettingModel();

  /// Get surah which has sajda verses
  List<SurahModel> get sajdaSurahs {
    return surahs.where((element) => element.isSajdaVerse).toList();
  }

  /// Get Juz with surahs (cached)
  List<List<SurahModel>> get juzList {
    if (_cachedJuzList != null && surahs.isNotEmpty) return _cachedJuzList!;
    List<List<SurahModel>> juz = List.generate(30, (_) => [], growable: false);
    for (var surah in surahs) {
      for (var element in surah.juzNumbers) {
        juz[element - 1].add(surah);
      }
    }
    if (surahs.isNotEmpty) _cachedJuzList = juz;
    return juz;
  }

  /// Get all surah verses
  List<VerseModel> get getAllVerses {
    List<VerseModel> verseList = [];
    for (var verse in surahs) {
      verseList.addAll(verse.verses);
    }
    return verseList;
  }

  /// Get all surah verses
  List<VerseModel> get getAllVerseTranslations {
    List<VerseModel> verseList = [];
    for (var verse in surahs) {
      verseList.addAll(verse.verses);
    }
    return verseList;
  }

  /// Selecting translation
  /// If translation is not downloaded - Download it
  /// If translation is downloaded then select translation
  Future<void> onTapTranslationAuthorCard(TranslationAuthor translationAuthor) async {
    switch (translationAuthor.verseTranslationState) {
      case EVerseTranslationState.download:
        translationAuthor.verseTranslationState = EVerseTranslationState.downloading;
        notifyListeners();
        var result = await translationService.downloadTranslationFromNetwork(translationAuthor);
        translationAuthor.verseTranslationState =
            result ? EVerseTranslationState.downloaded : EVerseTranslationState.download;

        break;
      case EVerseTranslationState.downloading:
        break;
      case EVerseTranslationState.downloaded:
        if (translationAuthor.isTranslationSelected) {
          if (translationService.selectedTranslationAuthors.length > 1) {
            translationAuthor.isTranslationSelected = false;
            TranslationDownloadManager.changeSelectedStateOfAuthor(translationAuthor.resourceId!, false);
          }
        } else {
          translationAuthor.isTranslationSelected = true;
          TranslationDownloadManager.changeSelectedStateOfAuthor(translationAuthor.resourceId!, true);
        }
        break;
    }
    notifyListeners();
  }

  /// Getting Local Setting Of quran From DB
  void getLocalSettingOfQuran() {
    localSetting = LocalDb.getLocalSettingOfQuran;
    _mushafZoom = LocalDb.getMushafZoom;
    _khatmPage = LocalDb.getKhatmPage;
    _recentPages = LocalDb.getRecentPages;
    notifyListeners();
  }

  /// Adding Local Setting Of quran to DB (instant UI update, async persist)
  Future<void> setLocalSettingOfQuran() async {
    notifyListeners();
    LocalDb.setLocalSettingOfQuran(localSetting);
  }

  /// Get all the [surahs] and verses from the [AssetQuranService]
  Future<void> getAllSurahs() async {
    surahs = await AssetQuranService.getAllOfSurahs();
    _cachedJuzList = null;
    notifyListeners();
  }

  /// Changing Quran Type
  changeQuranType(int index) {
    localSetting.quranType = EQuranType.values[index];
    setLocalSettingOfQuran();
  }

  /// Changing Reading Type
  changeReadingType(EReadOptions readOptions) {
    localSetting.readOptions = readOptions;
    setLocalSettingOfQuran();
  }

  /// Changing Layout Options
  changeLayoutOptions(ELayoutOptions layoutOptions) {
    localSetting.layoutOptions = layoutOptions;
    setLocalSettingOfQuran();
  }

  /// Changing Font Size
  changeFontSize(dynamic value) {
    localSetting.textScaleFactor = value;
    setLocalSettingOfQuran();
  }

  /// Changing Font Type
  changeFontType(String value) {
    localSetting.fontType = value;
    setLocalSettingOfQuran();
  }

  /// Changing arabic font type
  changeFontTypeArabic(String value) {
    localSetting.fontTypeArabic = value;
    setLocalSettingOfQuran();
  }

  /// Getting surah details theme
  SurahDetailsPageThemeModel get surahDetailsPageThemeColor =>
      AppColors.mushafColors.elementAt(localSetting.surahDetailsPageThemeIndex);

  /// Changing surah details background color
  changeSurahDetailsPageTheme(int index) {
    localSetting.surahDetailsPageThemeIndex = index;
    setLocalSettingOfQuran();
  }

  /// Delete a Downloaded Translation
  deleteTranslationAuthor(TranslationAuthor translationAuthor) async {
    await translationService.deleteTranslationAuthor(translationAuthor);
    notifyListeners();
  }
}
