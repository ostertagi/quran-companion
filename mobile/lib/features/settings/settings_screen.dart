import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/catalog.dart';
import '../../data/quran_repository.dart';
import '../../data/settings.dart';
import '../../downloads/download_controller.dart';
import '../../downloads/download_job.dart';
import '../downloads/downloads_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final update = ref.read(settingsProvider.notifier).update;
    final nameOf = ref.watch(localizedNameProvider);

    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: context.textTheme.titleSmall?.copyWith(
          color: context.colors.primary,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.preferences)),
      body: SafeArea(
        child: ListView(
          children: [
            title(l10n.general),
            _ChoiceTile(
              title: l10n.language,
              value: settings.languageCode,
              choices: supportedLanguages,
              onChanged: (value) =>
                  update((s) => s.copyWith(languageCode: value)),
            ),
            _ChoiceTile(
              title: l10n.theme,
              value: settings.theme,
              choices: {
                AppThemeId.light: l10n.themeLight,
                AppThemeId.sepia: l10n.themeSepia,
                AppThemeId.dark: l10n.themeDark,
              },
              onChanged: (value) => update((s) => s.copyWith(theme: value)),
            ),
            SwitchListTile(
              title: Text(l10n.dailyVerse),
              value: settings.dailyVerse,
              onChanged: (value) =>
                  update((s) => s.copyWith(dailyVerse: value)),
            ),
            SwitchListTile(
              title: Text(l10n.streamMissing),
              value: settings.streamMissing,
              onChanged: (value) =>
                  update((s) => s.copyWith(streamMissing: value)),
            ),
            title(l10n.quranPage),
            _ChoiceTile(
              title: l10n.readerMode,
              value: settings.readerMode,
              choices: {
                ReaderMode.singlePage: l10n.singlePage,
                ReaderMode.doublePage: l10n.doublePage,
              },
              onChanged: (value) =>
                  update((s) => s.copyWith(readerMode: value)),
            ),
            _ChoiceTile(
              title: l10n.pageFont,
              value: settings.qcfVersion,
              choices: {QcfVersion.v1: l10n.qcfV1, QcfVersion.v2: l10n.qcfV2},
              onChanged: (value) => _setPageFont(context, ref, value),
            ),
            SwitchListTile(
              title: Text(l10n.adaptiveFont),
              value: settings.adaptiveFont,
              onChanged: (value) =>
                  update((s) => s.copyWith(adaptiveFont: value)),
            ),
            if (!settings.adaptiveFont)
              _SizeTile(
                title: l10n.size,
                value: settings.pageFontSize,
                min: 18,
                max: 60,
                onChanged: (value) =>
                    update((s) => s.copyWith(pageFontSize: value)),
              ),
            SwitchListTile(
              title: Text(l10n.foregroundHighlight),
              value: settings.foregroundHighlight,
              onChanged: (value) =>
                  update((s) => s.copyWith(foregroundHighlight: value)),
            ),
            title(l10n.verseList),
            _ChoiceTile(
              title: l10n.verseFont,
              value: settings.verseType,
              choices: {
                VerseType.qcf: l10n.qcf,
                VerseType.hafs: l10n.hafs,
                VerseType.hafsAnnotated: l10n.hafsAnnotated,
                VerseType.warsh: l10n.warsh,
              },
              onChanged: (value) => update((s) => s.copyWith(verseType: value)),
            ),
            _SizeTile(
              title: l10n.verseFontSize,
              value: settings.verseFontSize,
              min: 16,
              max: 48,
              onChanged: (value) =>
                  update((s) => s.copyWith(verseFontSize: value)),
            ),
            SwitchListTile(
              title: Text(l10n.showTranslation),
              value: settings.showTranslation,
              onChanged: (value) =>
                  update((s) => s.copyWith(showTranslation: value)),
            ),
            title(l10n.tafsirTranslations),
            for (final (kind, label) in [
              (ContentKind.translation, l10n.translation),
              (ContentKind.tafsir, l10n.tafsir),
            ])
              _ChoiceTile(
                title: label,
                value: ref.watch(selectedSourceProvider(kind)),
                choices: {
                  for (final source in ref.watch(
                    installedSourcesProvider(kind),
                  ))
                    source: nameOf(source.name),
                },
                onChanged: (source) => update(
                  (s) => kind == ContentKind.tafsir
                      ? s.copyWith(tafsirId: source.id)
                      : s.copyWith(translationId: source.id),
                ),
              ),
            _SizeTile(
              title: l10n.contentFontSize,
              value: settings.contentFontSize,
              min: 12,
              max: 32,
              onChanged: (value) =>
                  update((s) => s.copyWith(contentFontSize: value)),
            ),
            ListTile(
              title: Text(l10n.downloadManager),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  context.push(const DownloadsScreen(tab: DownloadsTab.extras)),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _setPageFont(
    BuildContext context,
    WidgetRef ref,
    QcfVersion version,
  ) async {
    const job = QcfV2Job();
    if (version == QcfVersion.v2 && !ref.read(isInstalledProvider(job))) {
      final confirmed = await confirmDownload(
        context,
        title: context.l10n.filesMissing,
        message: context.l10n.missingFont,
      );
      if (!confirmed || !context.mounted) return;
      ref.read(downloadsProvider.notifier).add(const [job]);
      await context.push(const DownloadsScreen(tab: DownloadsTab.queue));
      return;
    }
    ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(qcfVersion: version));
  }
}

/// A setting with a few values, selected in a dialog.
class _ChoiceTile<T extends Object> extends StatelessWidget {
  const _ChoiceTile({
    required this.title,
    required this.value,
    required this.choices,
    required this.onChanged,
  });

  final String title;
  final T value;
  final Map<T, String> choices;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: Text(choices[value] ?? ''),
    onTap: () async {
      final selected = await showDialog<T>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(title),
          children: [
            for (final MapEntry(key: choice, value: label) in choices.entries)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(label),
                selected: choice == value,
                trailing: choice == value ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, choice),
              ),
          ],
        ),
      );
      if (selected != null && selected != value) onChanged(selected);
    },
  );
}

class _SizeTile extends StatelessWidget {
  const _SizeTile({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text('$title (${value.round()})'),
    subtitle: Slider(
      padding: const EdgeInsets.symmetric(vertical: 12),
      min: min,
      max: max,
      divisions: (max - min).round(),
      value: value.clamp(min, max),
      onChanged: onChanged,
    ),
  );
}
