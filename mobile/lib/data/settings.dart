import 'package:flutter/foundation.dart';

import 'quran_repository.dart';

enum AppThemeId { light, sepia, dark }

enum ReaderMode { singlePage, doublePage }

const supportedLanguages = {
  'en': 'English',
  'ar': 'العربية',
  'tr': 'Türkçe',
  'ru': 'русский',
  'id': 'Bahasa Indonesia',
  'es': 'Español',
};

@immutable
class Settings {
  const Settings({
    required this.languageCode,
    required this.theme,
    this.dailyVerse = true,
    this.reciterId = 'husary',
    this.streamMissing = true,
    this.playbackSpeed = 1,
    this.readerMode = ReaderMode.singlePage,
    this.verseList = false,
    this.qcfVersion = QcfVersion.v1,
    this.adaptiveFont = true,
    this.pageFontSize = 28,
    this.foregroundHighlight = true,
    this.verseType = VerseType.qcf,
    this.verseFontSize = 24,
    this.showTranslation = true,
    this.contentFontSize = 16,
    this.translationId = 'en_khattab',
    this.tafsirId = 'sa3dy',
    this.khatmahId = 0,
  });

  /// Settings stored as text in [values], completed with default values.
  factory Settings.fromMap(
    Map<String, String> values, {
    required String systemLanguage,
    required bool systemDark,
  }) {
    final defaults = Settings(
      languageCode: supportedLanguages.containsKey(systemLanguage)
          ? systemLanguage
          : 'en',
      theme: systemDark ? AppThemeId.dark : AppThemeId.light,
    );

    bool flag(String key, bool fallback) =>
        values[key] == null ? fallback : values[key] == 'true';
    double number(String key, double fallback) =>
        double.tryParse(values[key] ?? '') ?? fallback;
    T option<T extends Enum>(String key, List<T> options, T fallback) =>
        options.asNameMap()[values[key]] ?? fallback;

    final language = values['languageCode'];
    return Settings(
      languageCode: supportedLanguages.containsKey(language)
          ? language!
          : defaults.languageCode,
      theme: option('theme', AppThemeId.values, defaults.theme),
      dailyVerse: flag('dailyVerse', defaults.dailyVerse),
      reciterId: values['reciterId'] ?? defaults.reciterId,
      streamMissing: flag('streamMissing', defaults.streamMissing),
      playbackSpeed: number('playbackSpeed', defaults.playbackSpeed),
      readerMode: option('readerMode', ReaderMode.values, defaults.readerMode),
      verseList: flag('verseList', defaults.verseList),
      qcfVersion: option('qcfVersion', QcfVersion.values, defaults.qcfVersion),
      adaptiveFont: flag('adaptiveFont', defaults.adaptiveFont),
      pageFontSize: number('pageFontSize', defaults.pageFontSize),
      foregroundHighlight: flag(
        'foregroundHighlight',
        defaults.foregroundHighlight,
      ),
      verseType: option('verseType', VerseType.values, defaults.verseType),
      verseFontSize: number('verseFontSize', defaults.verseFontSize),
      showTranslation: flag('showTranslation', defaults.showTranslation),
      contentFontSize: number('contentFontSize', defaults.contentFontSize),
      translationId: values['translationId'] ?? defaults.translationId,
      tafsirId: values['tafsirId'] ?? defaults.tafsirId,
      khatmahId: int.tryParse(values['khatmahId'] ?? '') ?? defaults.khatmahId,
    );
  }

  final String languageCode;
  final AppThemeId theme;

  /// Whether to show the verse of the day when the app starts.
  final bool dailyVerse;
  final String reciterId;

  /// Whether to stream the verses that are not downloaded.
  final bool streamMissing;
  final double playbackSpeed;

  /// Number of mushaf pages displayed on wide screens.
  final ReaderMode readerMode;

  /// Whether narrow screens display the verses one by one with their
  /// translation, instead of the mushaf page.
  final bool verseList;
  final QcfVersion qcfVersion;

  /// Whether mushaf pages fit the screen, instead of using [pageFontSize].
  final bool adaptiveFont;
  final double pageFontSize;

  /// Whether the current verse is highlighted by the color of its text, instead
  /// of its background.
  final bool foregroundHighlight;
  final VerseType verseType;
  final double verseFontSize;
  final bool showTranslation;
  final double contentFontSize;
  final String translationId;
  final String tafsirId;

  /// The active khatmah.
  final int khatmahId;

  bool get isArabic => languageCode == 'ar';

  Map<String, String> toMap() => {
    'languageCode': languageCode,
    'theme': theme.name,
    'dailyVerse': '$dailyVerse',
    'reciterId': reciterId,
    'streamMissing': '$streamMissing',
    'playbackSpeed': '$playbackSpeed',
    'readerMode': readerMode.name,
    'verseList': '$verseList',
    'qcfVersion': qcfVersion.name,
    'adaptiveFont': '$adaptiveFont',
    'pageFontSize': '$pageFontSize',
    'foregroundHighlight': '$foregroundHighlight',
    'verseType': verseType.name,
    'verseFontSize': '$verseFontSize',
    'showTranslation': '$showTranslation',
    'contentFontSize': '$contentFontSize',
    'translationId': translationId,
    'tafsirId': tafsirId,
    'khatmahId': '$khatmahId',
  };

  Settings copyWith({
    String? languageCode,
    AppThemeId? theme,
    bool? dailyVerse,
    String? reciterId,
    bool? streamMissing,
    double? playbackSpeed,
    ReaderMode? readerMode,
    bool? verseList,
    QcfVersion? qcfVersion,
    bool? adaptiveFont,
    double? pageFontSize,
    bool? foregroundHighlight,
    VerseType? verseType,
    double? verseFontSize,
    bool? showTranslation,
    double? contentFontSize,
    String? translationId,
    String? tafsirId,
    int? khatmahId,
  }) => Settings(
    languageCode: languageCode ?? this.languageCode,
    theme: theme ?? this.theme,
    dailyVerse: dailyVerse ?? this.dailyVerse,
    reciterId: reciterId ?? this.reciterId,
    streamMissing: streamMissing ?? this.streamMissing,
    playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    readerMode: readerMode ?? this.readerMode,
    verseList: verseList ?? this.verseList,
    qcfVersion: qcfVersion ?? this.qcfVersion,
    adaptiveFont: adaptiveFont ?? this.adaptiveFont,
    pageFontSize: pageFontSize ?? this.pageFontSize,
    foregroundHighlight: foregroundHighlight ?? this.foregroundHighlight,
    verseType: verseType ?? this.verseType,
    verseFontSize: verseFontSize ?? this.verseFontSize,
    showTranslation: showTranslation ?? this.showTranslation,
    contentFontSize: contentFontSize ?? this.contentFontSize,
    translationId: translationId ?? this.translationId,
    tafsirId: tafsirId ?? this.tafsirId,
    khatmahId: khatmahId ?? this.khatmahId,
  );
}
