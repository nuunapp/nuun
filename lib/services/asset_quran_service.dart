import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import '../constants/json_path.dart';
import '../models/surah_model.dart';
import '../models/translation.dart';

List<SurahModel> _parseSurahs(String rawJson) {
  final result = json.decode(rawJson) as List;
  return result
      .map((e) => SurahModel.fromJson(e))
      .toList()
      .cast<SurahModel>();
}

List<VerseTranslation> _parseVerseTranslations(String rawJson) {
  final result = json.decode(rawJson)["translations"] as List;
  return result
      .map((e) => VerseTranslation.fromJson(e))
      .toList()
      .cast<VerseTranslation>();
}

List<TranslationCountry> _parseTranslationCountries(String rawJson) {
  final result = json.decode(rawJson) as List;
  return result
      .map((e) => TranslationCountry.fromJson(e))
      .toList()
      .cast<TranslationCountry>();
}

class AssetQuranService {
  AssetQuranService._();

  /// Get all surahs and verses from assets (parsed off the UI thread via compute)
  static Future<List<SurahModel>> getAllOfSurahs() async {
    final String data = await rootBundle.loadString(JsonPathConstants.quran);
    return compute(_parseSurahs, data);
  }

  static Future<List<VerseTranslation>> getVerseTranslationList(
      String languageCode) async {
    final String data = await rootBundle
        .loadString(JsonPathConstants.verseTranslations(languageCode));
    return compute(_parseVerseTranslations, data);
  }

  static Future<List<TranslationCountry>> getTranslations() async {
    final String data =
        await rootBundle.loadString(JsonPathConstants.translations);
    return compute(_parseTranslationCountries, data);
  }
}
