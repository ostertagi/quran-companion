import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/extensions.dart';
import 'core/providers.dart';
import 'core/theme.dart';
import 'features/reader/reader_screen.dart';
import 'l10n/app_localizations.dart';

class QuranCompanionApp extends ConsumerWidget {
  const QuranCompanionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (language, theme) = ref.watch(
      settingsProvider.select((s) => (s.languageCode, s.theme)),
    );
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildTheme(theme),
      home: const ReaderScreen(),
    );
  }
}
