import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';

/// Colors of the pages, taken from the themes of the desktop application.
@immutable
class ReaderColors extends ThemeExtension<ReaderColors> {
  const ReaderColors({
    required this.page,
    required this.text,
    required this.muted,
    required this.highlight,
  });

  final Color page;
  final Color text;

  /// Color of the header and footer of the pages.
  final Color muted;

  /// Color of the text of the current verse.
  final Color highlight;

  /// Color behind the current verse, when its text is not colored.
  Color get highlightBackground => highlight.withValues(alpha: 0.28);

  static ReaderColors of(BuildContext context) =>
      Theme.of(context).extension<ReaderColors>()!;

  static ReaderColors forTheme(AppThemeId id) => switch (id) {
    AppThemeId.light => const ReaderColors(
      page: Color(0xFFFFFFFF),
      text: Color(0xFF303030),
      muted: Color(0xFF767676),
      highlight: Color(0xFF1F6FC0),
    ),
    AppThemeId.sepia => const ReaderColors(
      page: Color(0xFFF7EBD5),
      text: Color(0xFF000000),
      muted: Color(0xFF72613F),
      highlight: Color(0xFF8A5A14),
    ),
    AppThemeId.dark => const ReaderColors(
      page: Color(0xFF1E1E1E),
      text: Color(0xFFDFDFDF),
      muted: Color(0xFFA0A0A0),
      highlight: Color(0xFF8AB4F8),
    ),
  };

  @override
  ReaderColors copyWith({
    Color? page,
    Color? text,
    Color? muted,
    Color? highlight,
  }) => ReaderColors(
    page: page ?? this.page,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    highlight: highlight ?? this.highlight,
  );

  @override
  ReaderColors lerp(ReaderColors? other, double t) => other == null
      ? this
      : ReaderColors(
          page: Color.lerp(page, other.page, t)!,
          text: Color.lerp(text, other.text, t)!,
          muted: Color.lerp(muted, other.muted, t)!,
          highlight: Color.lerp(highlight, other.highlight, t)!,
        );
}

ThemeData buildTheme(AppThemeId id) {
  final reader = ReaderColors.forTheme(id);
  final window = switch (id) {
    AppThemeId.light => const Color(0xFFF0F0F0),
    AppThemeId.sepia => const Color(0xFFFFF7EA),
    AppThemeId.dark => const Color(0xFF121212),
  };
  final raised = switch (id) {
    AppThemeId.light => const Color(0xFFFFFFFF),
    AppThemeId.sepia => const Color(0xFFEEE2CC),
    AppThemeId.dark => const Color(0xFF2E2E2E),
  };

  final colors =
      ColorScheme.fromSeed(
        seedColor: reader.highlight,
        brightness: id == AppThemeId.dark ? Brightness.dark : Brightness.light,
        dynamicSchemeVariant: DynamicSchemeVariant.neutral,
      ).copyWith(
        primary: reader.highlight,
        surface: window,
        onSurface: reader.text,
        onSurfaceVariant: reader.muted,
        surfaceContainerLowest: reader.page,
        surfaceContainerLow: reader.page,
        surfaceContainer: raised,
        surfaceContainerHigh: raised,
        surfaceContainerHighest: raised,
      );

  return ThemeData(
    colorScheme: colors,
    extensions: [reader],
    fontFamily: 'NotoSansDisplay',
    fontFamilyFallback: const ['ExpoArabic'],
    appBarTheme: const AppBarTheme(centerTitle: false),
    cardTheme: CardThemeData(
      color: reader.page,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
