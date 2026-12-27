import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:the_open_quran/constants/constants.dart';
import 'package:the_open_quran/providers/player_provider.dart';
import 'package:the_open_quran/providers/quran_provider.dart';
import 'package:the_open_quran/providers/search_provider.dart';

import '../database/local_db.dart';
import '../managers/surah_detail_navigation_manager.dart';
import '../models/reading_settings_model.dart';
import '../models/surah_model.dart';
import '../models/verse_model.dart';
import 'app_settings_provider.dart';
import 'bookmark_provider.dart';

class SurahDetailsProvider extends ChangeNotifier {
  /// Class Constructor
  SurahDetailsProvider(this._context, this.readingSettings, EQuranType quranType) {
    quranProvider.changeQuranType(quranType.index);
    // If opened by page number without explicit surahId, resolve the real surahId first
    if (readingSettings.surahDetailScreenMode == ESurahDetailScreenMode.surah &&
        readingSettings.surahId == 1 &&
        readingSettings.mushafPageNumber > 1) {
      readingSettings.surahId =
          quranProvider.surahIdForPage(readingSettings.mushafPageNumber);
    }
    getDisplayedSurahs();
    getDisplayedVerses();
    if (displayedVerses.isNotEmpty &&
        !displayedVerses
            .any((v) => v.pageNumber == readingSettings.mushafPageNumber)) {
      readingSettings.mushafPageNumber = displayedVerses.first.pageNumber ?? 1;
    }
    // Sync surahId to mushafPageNumber only if current surah doesn't contain this page
    final currentSurah = quranProvider.surahs.isNotEmpty
        ? quranProvider.surahs[
            readingSettings.surahIndex.clamp(0, quranProvider.surahs.length - 1)]
        : null;
    final pageInCurrentSurah = currentSurah != null &&
        (currentSurah.startPage ?? 0) <= readingSettings.mushafPageNumber &&
        (currentSurah.endPage ?? 0) >= readingSettings.mushafPageNumber;
    if (!pageInCurrentSurah) {
      readingSettings.surahId =
          quranProvider.surahIdForPage(readingSettings.mushafPageNumber);
    }

    // Defer provider writes until after first frame to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (readingSettings.isKhatmSession) {
        quranProvider.setKhatmPage(readingSettings.mushafPageNumber);
      } else {
        quranProvider.recordRecentPage(
          readingSettings.mushafPageNumber,
          readingSettings.surahId,
        );
      }
    });
    getMushafPageList();
  }

  /// Detail Screen Context
  final BuildContext _context;

  /// Reading settings model
  late ReadingSettingsModel readingSettings;

  /// [bool] checking if latin numbers are displayed in ayah
  bool isLatinNumber = false;

  /// Surah Details page - juz and surah toggle buttons
  EJuzSurahToggleOptions juzSurahToggleOptionType = EJuzSurahToggleOptions.juz;

  /// Juz List Type [EJuzListType]
  EJuzListType juzListType = EJuzListType.list;

  /// Get [QuranProvider]
  QuranProvider get quranProvider => _context.read<QuranProvider>();

  /// Get [AppSettingsProvider]
  AppSettingsProvider get appSettingsProvider => _context.read<AppSettingsProvider>();

  /// List of surahs which are displayed in the [SurahDetailsScreen] in [TranslationScreen]
  List<SurahModel> displayedSurahs = [];

  /// List of verses which are displayed in the [SurahDetailsScreen] in [TranslationScreen]
  List<VerseModel> displayedVerses = [];

  /// List of verses which are displayed in the [SurahDetailsScreen] in [ReadingScreen]
  List<List<SurahModel>> mushafPageList = [];

  /// Key of selected verse which long pressed for showMenu
  String? selectedVerseKey;

  /// Change selectedVerseKey with another selected verse key or null
  void changeSelectedVerseKey(String? selectedVerseKey) {
    this.selectedVerseKey = selectedVerseKey;
    notifyListeners();
  }

  /// Change ayat number from latin to arabic
  void changeAyahNumberStyle() {
    isLatinNumber = !isLatinNumber;
    notifyListeners();
  }

  /// Navigation to the specific verse
  int get jumpToVerseIndex {
    int value = displayedVerses.indexWhere((element) {
      return element.surahId == readingSettings.surahId && element.verseNumber == readingSettings.verseId;
    });
    return value == -1 ? 0 : value;
  }

  /// Navigation to the specific page
  int get jumpToMushafPageListIndex {
    int value = mushafPageList.indexWhere((element) {
      return element.first.verses.first.pageNumber == readingSettings.mushafPageNumber;
    });
    return value == -1 ? 0 : value;
  }

  /// Filters surahs which are going to be displayed in the page
  void getDisplayedSurahs() {
    displayedSurahs = [];
    if (quranProvider.localSetting.quranType == EQuranType.reading &&
        readingSettings.surahDetailScreenMode == ESurahDetailScreenMode.surah &&
        readingSettings.surahId == 1 &&
        readingSettings.mushafPageNumber > 1) {
      for (var surah in quranProvider.surahs) {
        for (var verse in surah.verses) {
          if (verse.pageNumber == readingSettings.mushafPageNumber) {
            displayedSurahs.add(quranProvider.surahs[verse.surahId! - 1]);
            return;
          }
        }
      }
    }

    switch (readingSettings.surahDetailScreenMode) {
      case ESurahDetailScreenMode.surah:
        displayedSurahs.add(quranProvider.surahs[readingSettings.surahIndex]);
        break;
      case ESurahDetailScreenMode.juz:
        List<SurahModel> list = [];
        for (var element in quranProvider.surahs) {
          var surah = element.juzSurahs(readingSettings.juzId);
          if (surah != null) list.add(surah);
        }
        displayedSurahs = list;
        break;
    }
  }

  /// Filters verses which are going to be displayed in the page
  void getDisplayedVerses() {
    List<VerseModel> verses = [];
    for (var element in displayedSurahs) {
      verses = verses + element.verses;
    }
    displayedVerses = verses;
  }

  /// Filters verses which are going to be displayed in the mushaf page
  void getMushafPageList() {
    List<List<SurahModel>> list = [];
    int pageNo = displayedVerses.first.pageNumber!;
    list.add(getSurahOfMushafPage(pageNo));
    for (var verse in displayedVerses) {
      if (verse.pageNumber != pageNo) {
        pageNo = verse.pageNumber!;
        list.add(getSurahOfMushafPage(pageNo));
      }
    }
    mushafPageList = list;
  }

  /// Filters surahs which are going to be displayed in mushaf page
  List<SurahModel> getSurahOfMushafPage(int pageNo) {
    List<SurahModel> list = [];
    for (var surah in displayedSurahs) {
      var newSurah = surah.surahOfMushafPage(pageNo);
      if (newSurah != null) list.add(newSurah);
    }
    return list;
  }

  /// Listens for the scroll list of the surah details screen
  /// Declares scroll position when it stops on specific surah and ayat
  listenToTranslationScreenList(int index) {
    var verse = displayedVerses[index];
    if (verse.verseNumber == readingSettings.verseId && verse.surahId == readingSettings.surahId) {
      return;
    }
    readingSettings.surahId = verse.surahId ?? 1;
    readingSettings.verseId = verse.verseNumber ?? 1;
    notifyListeners();
  }

  /// Listens for the scroll position of the surah details screen mushaf page
  /// Declares scroll position when it stops on specific surah and ayat
  listenToReadingScreenList(int index) {
    var pageNumber = mushafPageList[index].first.verses.first.pageNumber;
    if (pageNumber == readingSettings.mushafPageNumber) {
      return;
    }
    readingSettings.mushafPageNumber = pageNumber ?? 1;
    notifyListeners();
  }

  /// Called when user swipes to a new Mushaf page (1..604) in ReadingScreen
  Timer? _persistPageTimer;
  VoidCallback? _pendingPersist;

  @override
  void dispose() {
    _persistPageTimer?.cancel();
    _persistPageTimer = null;
    if (_pendingPersist != null) {
      final flush = _pendingPersist!;
      _pendingPersist = null;
      try {
        flush();
      } catch (_) {}
    }
    super.dispose();
  }

  void onMushafPageChanged(int pageNumber) {
    if (pageNumber == readingSettings.mushafPageNumber) return;
    readingSettings.mushafPageNumber = pageNumber;
    readingSettings.surahId = quranProvider.surahIdForPage(pageNumber);
    notifyListeners();
    // Defer GetStorage disk write + HomeScreen rebuild until after swipe settles
    _persistPageTimer?.cancel();
    final qp = quranProvider;
    final targetSurah = readingSettings.surahId;
    final isKhatm = readingSettings.isKhatmSession;
    _pendingPersist = () {
      if (isKhatm) {
        qp.setKhatmPage(pageNumber);
      } else {
        qp.recordRecentPage(pageNumber, targetSurah);
      }
      LocalDb.setLastRoute({
        'type': 'surah',
        'surahId': targetSurah,
        'page': pageNumber,
        'verseId': readingSettings.verseId,
        'quranType': qp.localSetting.quranType.index,
        'isKhatm': isKhatm,
      });
    };
    _persistPageTimer = Timer(const Duration(milliseconds: 450), () {
      final flush = _pendingPersist;
      _pendingPersist = null;
      flush?.call();
    });
  }

  /// [SurahDetailsScreen] app bar title
  String get appBarTitle {
    switch (quranProvider.localSetting.quranType) {
      case EQuranType.translation:
        return quranProvider.surahs[readingSettings.surahIndex].nameSimple ?? "";
      case EQuranType.reading:
        return quranProvider.surahNameForPage(
          readingSettings.mushafPageNumber,
          surahId: readingSettings.surahId,
        );
    }
  }

  /// [SurahDetailsScreen] app bar description
  String get appBarDescription {
    VerseModel verse;
    switch (quranProvider.localSetting.quranType) {
      case EQuranType.translation:
        verse = quranProvider.surahs[readingSettings.surahIndex].verses[readingSettings.verseIndex];
        break;
      case EQuranType.reading:
        var index = displayedVerses.indexWhere((element) => element.pageNumber == readingSettings.mushafPageNumber);
        if (index == -1) return "";
        verse = displayedVerses[index];
    }
    return "${_context.translate.juz} ${verse.juzNumber} | ${_context.translate.hizb} ${verse.hizbNumber} - ${_context.translate.page} ${verse.pageNumber}";
  }

  VerseModel? _firstVerseOfPage(int pageNumber) {
    for (final surah in quranProvider.surahs) {
      for (final v in surah.verses) {
        if (v.pageNumber == pageNumber) return v;
      }
    }
    return null;
  }

  /// [SurahDetailsScreen] app Bar Bookmark is Active
  bool get appBarBookmarkActive {
    final bookMarks = LocalDb.getBookmarks;
    if (quranProvider.localSetting.quranType == EQuranType.reading) {
      return bookMarks.any(
        (b) =>
            b.bookmarkType == EBookMarkType.page &&
            b.verseModel.pageNumber == readingSettings.mushafPageNumber,
      );
    }
    final surahId = quranProvider.surahs[readingSettings.surahIndex].id;
    if (surahId == null) return false;
    return bookMarks.any(
      (b) =>
          b.bookmarkType == EBookMarkType.surah &&
          b.verseModel.surahId == surahId,
    );
  }

  /// Change App Bar BookMark Icon State
  Future<void> onTapAppBarBookmarkIcon(bool isActive) async {
    if (quranProvider.localSetting.quranType == EQuranType.reading) {
      final verse = _firstVerseOfPage(readingSettings.mushafPageNumber);
      if (verse == null) return;
      if (isActive) {
        await _context
            .read<BookmarkProvider>()
            .deleteBookmark(verse, EBookMarkType.page);
      } else {
        await _context
            .read<BookmarkProvider>()
            .addBookmark(verse, EBookMarkType.page);
      }
      notifyListeners();
      return;
    }

    final verse = quranProvider
        .surahs[readingSettings.surahIndex].verses[readingSettings.verseIndex];
    if (isActive) {
      await _context
          .read<BookmarkProvider>()
          .deleteBookmark(verse, EBookMarkType.surah);
    } else {
      await _context
          .read<BookmarkProvider>()
          .addBookmark(verse, EBookMarkType.surah);
    }
    notifyListeners();
  }

  onTapSoundIcon(bool isPlaying) {
    onTapVerseCardPlayOrPause(0, isPlaying);
  }

  /// Play or Pause The Verses
  void onTapVerseCardPlayOrPause(int index, bool isPlaying) {
    _context.read<PlayerProvider>().onTapPlayOrPause(index, isPlaying, displayedVerses);
  }

  /// Play The Mushaf Page
  void playTheMushafPage(bool isPlaying, int surahId) {
    var index = displayedSurahs.indexWhere((element) => element.id == surahId);
    List<VerseModel> selectedVerses = index == -1 ? [] : displayedSurahs[index].verses;
    _context.read<PlayerProvider>().onTapPlayOrPause(0, isPlaying, selectedVerses);
  }

  /// Changing reading style in the home page
  /// EX: [Translation] or [Reading]
  void changeQuranType(int index) {
    quranProvider.localSetting.quranType = EQuranType.values.elementAt(index);
    switch (quranProvider.localSetting.quranType) {
      case EQuranType.translation:
        int index = displayedVerses.indexWhere((element) => element.pageNumber == readingSettings.mushafPageNumber);
        if (index != -1) {
          readingSettings.surahId = displayedVerses[index].surahId ?? 1;
          readingSettings.verseId = displayedVerses[index].verseNumber ?? 1;
        }
        break;
      case EQuranType.reading:
        readingSettings.mushafPageNumber =
            quranProvider.surahs[readingSettings.surahIndex].verses[readingSettings.verseIndex].pageNumber!;
    }
    notifyListeners();
  }

  /// Changing reading mode
  void changeReadingMode() {
    readingSettings.isReadingMode = !readingSettings.isReadingMode;
    if (readingSettings.isReadingMode == true) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    }
    notifyListeners();
  }

  /// Change type juz, surah or search
  changeJuzOrSurahToggleOptionType(EJuzSurahToggleOptions newOptionType) {
    juzSurahToggleOptionType = newOptionType;
    notifyListeners();
  }

  /// Change list type in [HomeScreen]
  /// Grid view or list view
  changeJuzListType(EJuzListType newListType) {
    juzListType = newListType;
    notifyListeners();
  }

  /// Changing between toggle buttons and search bar
  changeToggleSearchOptions(EToggleSearchOptions newOptionType) {
    _context.read<SearchProvider>().toggleSearchOptions = newOptionType;
    notifyListeners();
  }

  /// Share verse
  Future shareVerse(VerseModel verseModel, int index) async {
    String verseText = verseModel.text!;
    final translationText = _context.read<QuranProvider>().translationService.translationsOfVerse(verseModel.id!).map((e) => e.text ?? "").where((text) => text.trim().isNotEmpty).join("\n");
    if (_context.read<QuranProvider>().localSetting.readOptions == EReadOptions.translation && translationText.isNotEmpty) {
      verseText = translationText;
    } else if (_context.read<QuranProvider>().localSetting.readOptions == EReadOptions.surahAndTranslation && translationText.isNotEmpty) {
      verseText =
          "${verseModel.text!}\n$translationText";
    }
    await Share.share(verseText);
  }

  /// Bottom bar previous function
  void previousButtonOnTap() {
    if (readingSettings.surahId > 1 ) {
      Navigator.pop(_context);
      SurahDetailNavigationManager.goToSurah(_context, readingSettings.surahId - 1);
    }
    notifyListeners();
  }

  /// Bottom bar up arrow function
  void beggingOfSurahButtonOnTap() {
    Navigator.pop(_context);
    SurahDetailNavigationManager.goToSurah(_context, readingSettings.surahId);
    notifyListeners();
  }

  /// Bottom bar next function
  void nextButtonOnTap() {
    if (readingSettings.surahId < 114) {
      Navigator.pop(_context);
      SurahDetailNavigationManager.goToSurah(_context, readingSettings.surahId + 1);
    }
    notifyListeners();
  }
}
