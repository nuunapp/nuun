import '../constants/enums.dart';

class LocalSettingModel {
  EQuranType quranType;
  EReadOptions readOptions;
  ELayoutOptions layoutOptions;
  double textScaleFactor;
  int surahDetailsPageThemeIndex;
  String fontType = "Nunito";
  String fontTypeArabic = "Amiri Quran";

  LocalSettingModel({
    this.quranType = EQuranType.reading,
    this.layoutOptions = ELayoutOptions.justify,
    this.readOptions = EReadOptions.surahAndTranslation,
    this.textScaleFactor = 1.05,
    this.surahDetailsPageThemeIndex = 0,
    this.fontType = "Nunito",
    this.fontTypeArabic = "Amiri Quran",
  });

  @override
  String toString() {
    return 'LocalSettingModel{quranType: $quranType, readOptions: $readOptions, layoutOptions: $layoutOptions, textScaleFactor: $textScaleFactor, fontType: $fontType, fontTypeArabic: $fontTypeArabic}';
  }

  factory LocalSettingModel.fromJson(Map<String, dynamic> json) =>
      LocalSettingModel(
        quranType: json['quranType'] != null
            ? EQuranType.values[json['quranType']]
            : EQuranType.reading,
        readOptions: json['readOptions'] != null
            ? EReadOptions.values[json['readOptions']]
            : EReadOptions.surahAndTranslation,
        layoutOptions: json['layoutOptions'] != null
            ? ELayoutOptions.values[json['layoutOptions']]
            : ELayoutOptions.justify,
        textScaleFactor: json['textScaleFactor'] ?? 1.05,
        surahDetailsPageThemeIndex: json['mushafBackgroundColorIndex'] ?? 0,
        fontType: json['fontType'] ?? "Nunito",
        fontTypeArabic: json['fontTypeArabic'] ?? "Amiri Quran",
      );

  Map<String, dynamic> toJson() => {
        'quranType': quranType.index,
        'readOptions': readOptions.index,
        'layoutOptions': layoutOptions.index,
        'textScaleFactor': textScaleFactor,
        'mushafBackgroundColorIndex': surahDetailsPageThemeIndex,
        'fontType': fontType,
        'fontTypeArabic': fontTypeArabic,
      };
}
