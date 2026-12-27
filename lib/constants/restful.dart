class RestfulConstants {
  /// Sheikh Muhammad Ayyub (128kbps ayah-by-ayah via EveryAyah)
  static const String _ayyubBaseUrl =
      'https://everyayah.com/data/Muhammad_Ayyoub_128kbps/';

  /// Fallback base URL
  static const String _baseUrl = 'https://verses.quran.com/';

  /// Getting verse audio Url (fallback)
  static String getAudioUrlOfVerse(String audioUrl) => '$_baseUrl$audioUrl';

  /// Ayah-by-ayah MP3 URL for Sheikh Muhammad Ayyub
  static String getAyyubAudioUrl(int surahId, int verseNumber) {
    final s = surahId.toString().padLeft(3, '0');
    final v = verseNumber.toString().padLeft(3, '0');
    return '$_ayyubBaseUrl$s$v.mp3';
  }

  /// Quran.com API end-point for the verse translations
  static String verseTranslation(int resourceId) =>
      "https://api.quran.com/api/v4/quran/translations/$resourceId";
}
