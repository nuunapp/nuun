import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

import '../constants/enums.dart';
import '../models/bookmark_model.dart';
import '../models/local_setting_model.dart';
import '../models/recent_model.dart';
import '../models/verse_model.dart';

class LocalDb {
  LocalDb._();

  static final GetStorage _localDbBox = GetStorage('FabrikodQuran');

  /// Get locale from local database
  static Locale? get getLocale {
    String? code = _localDbBox.read('languageCode');
    if (code == null) return null;
    return Locale(code);
  }

  /// Change locale from local database
  static Future<Locale?> setLocale(String languageCode) async {
    await _localDbBox.write('languageCode', languageCode);
    return getLocale;
  }

  /// Get theme mode from local database
  static EThemeModes get getThemeMode {
    int? value = _localDbBox.read('themeMode');
    if (value == null) return EThemeModes.light;
    return EThemeModes.values[value];
  }

  /// Change theme mode from local database
  static Future<EThemeModes> setThemeMode(EThemeModes appThemeMode) async {
    await _localDbBox.write('themeMode', appThemeMode.index);
    return getThemeMode;
  }

  /// Get favorite verses
  static List<VerseModel> get getFavoriteVerses {
    var favoriteList = (_localDbBox.read('favoriteVerses') as List?) ?? [];
    return favoriteList
        .map((e) => VerseModel.fromJson(e))
        .toList()
        .cast<VerseModel>();
  }

  /// Add verse model into favorite list and save to db
  static Future<List<VerseModel>> addVerseToFavorites(
      VerseModel verseModel) async {
    var favoriteList = getFavoriteVerses;
    favoriteList.add(verseModel);
    var value = favoriteList.map((e) => e.toJson()).toList();
    await _localDbBox.write('favoriteVerses', value);
    return getFavoriteVerses;
  }

  /// Delete verse model from the favorite list from db
  static Future<List<VerseModel>> deleteVerseFromTheFavorites(
      VerseModel verseModel) async {
    var favoriteList = getFavoriteVerses;
    favoriteList.removeWhere((element) => element.id == verseModel.id);
    var value = favoriteList.map((e) => e.toJson()).toList();
    await _localDbBox.write('favoriteVerses', value);
    return getFavoriteVerses;
  }

  /// Get bookmarks from db
  static List<BookMarkModel> get getBookmarks {
    var bookmarkList = (_localDbBox.read('bookmarks') as List?) ?? [];
    return bookmarkList
        .map((e) => BookMarkModel.fromJson(e))
        .toList()
        .cast<BookMarkModel>();
  }

  /// Add bookmark in db
  static Future<List<BookMarkModel>> addBookmark(BookMarkModel bookMark) async {
    var bookmarkList = getBookmarks;
    bookmarkList.add(bookMark);
    var value = bookmarkList.map((e) => e.toJson()).toList();
    await _localDbBox.write('bookmarks', value);
    return getBookmarks;
  }

  /// Delete bookmark from db
  static Future<List<BookMarkModel>> deleteBookmark(
      BookMarkModel bookMark) async {
    var bookmarkList = getBookmarks;
    bookmarkList.removeWhere((element) => element == bookMark);
    var value = bookmarkList.map((e) => e.toJson()).toList();
    await _localDbBox.write('bookmarks', value);
    return getBookmarks;
  }

  /// Get recents from db
  static List<RecentModel>get getRecents {
    var recentList = (_localDbBox.read('recents') as List?) ?? [];
    return recentList
        .map((e) => RecentModel.fromJson(e))
        .toList()
        .cast<RecentModel>();
  }

  /// Add recent visited in db
  static Future<List<RecentModel>> addRecent(RecentModel recent) async {
    /// Checking if user clicked on same surah, juz, page or recent
    /// Do not add it to the list
    if(getRecents.isNotEmpty){
    var firstRecents = getRecents.reversed.first;
      if (firstRecents.index == recent.index) {
        return getRecents;
      }
    }
    var recentsList = getRecents;
    recentsList.add(recent);
    var value = recentsList.map((e) => e.toJson()).toList();
    await _localDbBox.write('recents', value);
    return getRecents;
  }

  /// Getting Local Settings Of Quran from Db
  static LocalSettingModel get getLocalSettingOfQuran {
    var result = _localDbBox.read('localSettingOfQuran_v5');
    if (result == null) return LocalSettingModel();
    return LocalSettingModel.fromJson(result);
  }

  /// Adding Local Settings Of Quran to Db
  static Future<LocalSettingModel> setLocalSettingOfQuran(
      LocalSettingModel localSetting) async {
    await _localDbBox.write('localSettingOfQuran_v5', localSetting.toJson());
    return getLocalSettingOfQuran;
  }

  /// Last exact Mushaf page read (1..604)
  static int? get getLastReadPage => _localDbBox.read('nuun_last_page') as int?;

  static int? get getLastReadSurahId =>
      _localDbBox.read('nuun_last_surah') as int?;

  static Future<void> setLastReadPosition(int page, int surahId) async {
    await _localDbBox.write('nuun_last_page', page);
    await _localDbBox.write('nuun_last_surah', surahId);
  }

  /// Mushaf reading zoom scale (1.0 = exact 15-line Mushaf, >1.0 = centered reflow)
  static double get getMushafZoom {
    final val = _localDbBox.read('nuun_mushaf_zoom');
    if (val is num) return val.toDouble().clamp(1.0, 2.2);
    return 1.0;
  }

  static Future<void> setMushafZoom(double zoom) async {
    await _localDbBox.write('nuun_mushaf_zoom', zoom.clamp(1.0, 2.2));
  }

  /// Dedicated Khatm page (1..604), separate from Recents
  static int get getKhatmPage {
    final val = _localDbBox.read('nuun_khatm_page');
    if (val is num) return val.toInt().clamp(1, 604);
    return 1;
  }

  static Future<void> setKhatmPage(int page) async {
    await _localDbBox.write('nuun_khatm_page', page.clamp(1, 604));
  }

  /// Clean 2-item Recents list: [{"p": pageNumber, "s": surahId}, ...]
  static List<Map<String, int>> get getRecentPages {
    final raw = _localDbBox.read('nuun_recent_pages');
    if (raw is! List) return [];
    final out = <Map<String, int>>[];
    for (final item in raw) {
      if (item is Map) {
        final p = (item['p'] as num?)?.toInt();
        final s = (item['s'] as num?)?.toInt();
        if (p != null && s != null) {
          out.add({'p': p.clamp(1, 604), 's': s.clamp(1, 114)});
        }
      }
    }
    return out;
  }

  static Future<List<Map<String, int>>> saveRecentPage(
      int page, int surahId) async {
    final list = getRecentPages;
    // Deduplicate by surahId so advancing within the same surah updates its page
    list.removeWhere((e) => e['s'] == surahId);
    list.insert(0, {'p': page.clamp(1, 604), 's': surahId.clamp(1, 114)});
    if (list.length > 2) {
      list.removeRange(2, list.length);
    }
    await _localDbBox.write('nuun_recent_pages', list);
    return list;
  }

  /// Cached offline GPS coordinates + WMM magnetic declination for Qibla
  static double? get getQiblaLat => (_localDbBox.read('nuun_qibla_lat') as num?)?.toDouble();
  static double? get getQiblaLon => (_localDbBox.read('nuun_qibla_lon') as num?)?.toDouble();
  static double get getQiblaDeclination =>
      (_localDbBox.read('nuun_qibla_decl') as num?)?.toDouble() ?? 0.0;

  static Future<void> setQiblaLocation(double lat, double lon, double declination) async {
    await _localDbBox.write('nuun_qibla_lat', lat);
    await _localDbBox.write('nuun_qibla_lon', lon);
    await _localDbBox.write('nuun_qibla_decl', declination);
  }

  /// Optional offline Quran Whisper voice features (OFF by default)
  static bool get getVoiceEnabled =>
      (_localDbBox.read('nuun_voice_enabled') as bool?) ?? false;

  static Future<void> setVoiceEnabled(bool enabled) async {
    await _localDbBox.write('nuun_voice_enabled', enabled);
  }

  /// Last active navigation state (tab + optional open Surah or Dhikr counter)
  static int get getLastTabIndex =>
      (_localDbBox.read('nuun_last_tab') as num?)?.toInt() ?? 0;

  static Future<void> setLastTabIndex(int index) async {
    await _localDbBox.write('nuun_last_tab', index.clamp(0, 3));
  }

  static Map<String, dynamic>? get getLastRoute {
    final raw = _localDbBox.read('nuun_last_route');
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    return null;
  }

  static Future<void> setLastRoute(Map<String, dynamic>? route) async {
    if (route == null) {
      await _localDbBox.remove('nuun_last_route');
    } else {
      await _localDbBox.write('nuun_last_route', route);
    }
  }

  /// Showcase delete button
  static bool get getShowCase {
    bool showCase = _localDbBox.read("showCase") ?? false;
    return showCase;
  }

  /// Set Showcase delete button
  static setShowCase(bool showCase) async {
    await _localDbBox.write("showCase", showCase);
  }
}
