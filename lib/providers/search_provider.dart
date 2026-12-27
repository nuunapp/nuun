import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/enums.dart';
import '../managers/surah_detail_navigation_manager.dart';
import '../models/surah_model.dart';
import '../models/verse_model.dart';
import '../utils/utils.dart';
import '../widgets/tags/custom_tag_list.dart';
import 'quran_provider.dart';

class AyahSearchHit {
  final VerseModel verse;
  final String surahName;
  final String translation;

  const AyahSearchHit({
    required this.verse,
    required this.surahName,
    required this.translation,
  });
}

class SearchProvider extends ChangeNotifier {
  SearchProvider(this._context);

  TextEditingController textEditingController = TextEditingController();
  late FocusNode searchBarFocusNode = FocusNode();
  final BuildContext _context;

  /// Search mode: 0 = Surah (default), 1 = Ayah (Arabic & English)
  int searchModeIndex = 0;

  List<SurahModel> filteredSurahSearch = [];
  List<AyahSearchHit> filteredAyahHits = [];
  VerseModel? directVerseJump;

  String query = '';
  bool isFieldEmpty = true;
  bool isSearchButtonTapped = false;
  int? filterPageNumber;
  int? filterJuzNumber;

  EToggleSearchOptions toggleSearchOptions = EToggleSearchOptions.toggles;
  EJuzListType juzListType = EJuzListType.list;
  EJuzSurahToggleOptions juzSurahToggleOptionType = EJuzSurahToggleOptions.juz;

  /// Cached normalized Arabic text per verseId for instant <10ms offline search
  Map<int, String>? _normalizedArabicCache;

  static final RegExp _arabicDiacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );

  static String _normalizeLatin(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r"[-'`’\s]"), '');
  }

  static String _normalizeArabic(String s) {
    return s
        .replaceAll(_arabicDiacritics, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .trim();
  }

  void setSearchMode(int index) {
    if (searchModeIndex == index) return;
    searchModeIndex = index;
    onSearchFieldChanged();
  }

  void handleSearchSubmitted(String query) {
    this.query = query.trim();
    onSearchFieldChanged();
  }

  Widget get buildSearchTags {
    return CustomTagList(
      tags: const [
        "Al-Fatihah",
        "Al-Mulk",
        "Ya-Sin",
        "Al-Kahf",
        "Maryam",
      ],
      selectedTag: selectedTag,
    );
  }

  void onSearchFieldChanged() {
    if (query.isNotEmpty) {
      isFieldEmpty = false;
      isSearchButtonTapped = true;
      _parseDirectVerseReference(query);
      if (searchModeIndex == 0) {
        filterSurahSearchResults(query);
        filterByPageAndJuzNumber(query);
        filteredAyahHits = [];
      } else {
        filteredSurahSearch = [];
        filterPageNumber = null;
        filterJuzNumber = null;
        filterAyahSearch(query);
      }
    } else {
      isFieldEmpty = true;
      isSearchButtonTapped = false;
      filteredSurahSearch = [];
      filteredAyahHits = [];
      directVerseJump = null;
      filterPageNumber = null;
      filterJuzNumber = null;
    }
    notifyListeners();
  }

  void _parseDirectVerseReference(String q) {
    directVerseJump = null;
    final match = RegExp(r'^(\d{1,3})\s*[:.\s]\s*(\d{1,3})$').firstMatch(q);
    if (match == null) return;
    final surahId = int.tryParse(match.group(1)!);
    final verseNum = int.tryParse(match.group(2)!);
    if (surahId == null || verseNum == null) return;
    final surahs = _context.read<QuranProvider>().surahs;
    if (surahId < 1 || surahId > surahs.length) return;
    final surah = surahs[surahId - 1];
    if (verseNum < 1 || verseNum > surah.verses.length) return;
    directVerseJump = surah.verses[verseNum - 1];
  }

  void filterSurahSearchResults(String queryText) {
    final rawLower = queryText.toLowerCase();
    final normQuery = _normalizeLatin(queryText);
    final normArabic = _normalizeArabic(queryText);
    final surahs = _context.read<QuranProvider>().surahs;

    final startsWith = <SurahModel>[];
    final contains = <SurahModel>[];

    for (final surah in surahs) {
      final simple = surah.nameSimple ?? '';
      final normSimple = _normalizeLatin(simple);
      final strippedPrefix = normSimple.replaceFirst(
        RegExp(r'^(al|ar|as|an|at|ad|az|ash)'),
        '',
      );
      final normComplex = _normalizeLatin(surah.nameComplex ?? '');
      final normTranslated = (surah.nameTranslated ?? '').toLowerCase();
      final surahAr = _normalizeArabic(surah.nameArabic ?? '');

      if (surah.id.toString() == rawLower ||
          (normQuery.isNotEmpty &&
              (normSimple.startsWith(normQuery) ||
                  strippedPrefix.startsWith(normQuery)))) {
        startsWith.add(surah);
      } else if ((normQuery.isNotEmpty &&
              (normSimple.contains(normQuery) ||
                  normComplex.contains(normQuery))) ||
          normTranslated.contains(rawLower) ||
          (normArabic.isNotEmpty && surahAr.contains(normArabic))) {
        contains.add(surah);
      }
    }

    filteredSurahSearch = [...startsWith, ...contains];
  }

  void filterAyahSearch(String queryText) {
    final trimmed = queryText.trim();
    if (trimmed.length < 2) {
      filteredAyahHits = [];
      return;
    }

    final quran = _context.read<QuranProvider>();
    final surahs = quran.surahs;
    final isArabicQuery = RegExp(r'[\u0600-\u06FF]').hasMatch(trimmed);
    final normArabicQ = isArabicQuery ? _normalizeArabic(trimmed) : '';
    final lowerEnglishQ = trimmed.toLowerCase();

    if (isArabicQuery && _normalizedArabicCache == null) {
      _normalizedArabicCache = {};
      for (final surah in surahs) {
        for (final v in surah.verses) {
          if (v.id != null && v.text != null) {
            _normalizedArabicCache![v.id!] = _normalizeArabic(v.text!);
          }
        }
      }
    }

    final hits = <AyahSearchHit>[];
    const maxHits = 30;

    for (final surah in surahs) {
      final sName = surah.nameSimple ?? '';
      for (final v in surah.verses) {
        final vid = v.id;
        if (vid == null) continue;
        final translations = quran.translationService.translationsOfVerse(vid);
        final engText = translations.isNotEmpty ? (translations.first.text ?? '') : '';

        bool matched = false;
        if (isArabicQuery) {
          final normText = _normalizedArabicCache?[vid] ?? '';
          if (normArabicQ.isNotEmpty && normText.contains(normArabicQ)) {
            matched = true;
          }
        } else {
          if (engText.toLowerCase().contains(lowerEnglishQ)) {
            matched = true;
          }
        }

        if (matched) {
          hits.add(AyahSearchHit(
            verse: v,
            surahName: sName,
            translation: engText,
          ));
          if (hits.length >= maxHits) break;
        }
      }
      if (hits.length >= maxHits) break;
    }

    filteredAyahHits = hits;
  }

  void filterByPageAndJuzNumber(String queryText) {
    filterPageNumber = null;
    filterJuzNumber = null;
    if (Utils.isNumeric(queryText)) {
      final n = int.tryParse(queryText);
      if (n != null && n >= 1 && n <= 604) {
        filterPageNumber = n;
        if (n <= 30) filterJuzNumber = n;
      }
    }
  }

  void selectedTag(String selectedTag) {
    textEditingController.text = selectedTag;
    handleSearchSubmitted(selectedTag);
    searchBarFocusNode.requestFocus();
  }

  void clearSearchField(BuildContext context) {
    if (textEditingController.text.isNotEmpty) {
      textEditingController.clear();
      query = '';
      filterPageNumber = null;
      filterJuzNumber = null;
      filteredSurahSearch = [];
      filteredAyahHits = [];
      directVerseJump = null;
      searchBarFocusNode.requestFocus();
      isSearchButtonTapped = false;
      isFieldEmpty = true;
      notifyListeners();
    } else {
      Utils.unFocus();
      changeToggleSearchOptions(EToggleSearchOptions.toggles);
    }
  }

  void changeToggleSearchOptions(EToggleSearchOptions newOptionType) {
    toggleSearchOptions = newOptionType;
    if (newOptionType == EToggleSearchOptions.toggles) {
      searchModeIndex = 0;
    }
    notifyListeners();
  }

  bool get isSearchResultEmpty {
    return (filteredAyahHits.isEmpty &&
            filteredSurahSearch.isEmpty &&
            directVerseJump == null &&
            filterPageNumber == null &&
            filterJuzNumber == null) &&
        isSearchButtonTapped &&
        (searchModeIndex == 0 || query.length >= 2);
  }

  bool get isSearchResultDisplayed {
    return filteredAyahHits.isNotEmpty ||
        filteredSurahSearch.isNotEmpty ||
        directVerseJump != null ||
        filterPageNumber != null ||
        filterJuzNumber != null;
  }

  Future<void> goToSurah(BuildContext context, int surahId, bool isHome,
      {int verseId = 1}) async {
    if (!isHome) Navigator.pop(context);
    await SurahDetailNavigationManager.goToSurah(context, surahId,
        verseId: verseId);
    notifyListeners();
  }

  Future<void> goToJuz(BuildContext context, int juzId, bool isHome) async {
    if (!isHome) Navigator.pop(context);
    await SurahDetailNavigationManager.goToJuz(context, juzId);
    notifyListeners();
  }

  Future<void> goToMushaf(BuildContext context, int pageNumber, bool isHome,
      {int? surahId}) async {
    if (!isHome) Navigator.pop(context);
    await SurahDetailNavigationManager.goToMushaf(
      context,
      pageNumber,
      surahId: surahId,
    );
    notifyListeners();
  }

  void changeJuzListType(EJuzListType newListType) {
    juzListType = newListType;
    notifyListeners();
  }

  void changeJuzOrSurahToggleOptionType(EJuzSurahToggleOptions newOptionType) {
    juzSurahToggleOptionType = newOptionType;
    notifyListeners();
  }
}
