import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/catalog.dart';
import '../../data/settings_repository.dart';
import '../../data/verse.dart';
import '../../data/verse_formatter.dart';
import '../../widgets/verse_card.dart';
import '../../widgets/verse_text.dart';

const _key = 'verseOfTheDay';

String _dayOf(DateTime date) => date.toIso8601String().substring(0, 10);

/// The verse picked for the day of [now], and whether it has just been picked.
({Verse verse, bool isNew}) verseOfTheDay(
  SettingsRepository storage, {
  DateTime? now,
  Random? random,
}) {
  final day = _dayOf(now ?? DateTime.now());
  // Stored as "<day> <verse id>".
  if (storage.load()[_key]?.split(' ') case [final savedDay, final id]
      when savedDay == day) {
    return (verse: Verse.fromId(int.parse(id)), isNew: false);
  }
  final id = (random ?? Random()).nextInt(verseCount) + 1;
  storage.save(_key, '$day $id');
  return (verse: Verse.fromId(id), isNew: true);
}

/// Shows the verse of the day the first time that the app starts each day.
void showVerseOfTheDayOnStart(BuildContext context, WidgetRef ref) {
  if (!ref.read(settingsProvider).dailyVerse) return;
  final (:verse, :isNew) = verseOfTheDay(ref.read(settingsRepositoryProvider));
  if (isNew) _show(context, verse);
}

Future<void> showVerseOfTheDay(BuildContext context) => _show(
  context,
  verseOfTheDay(
    ProviderScope.containerOf(context).read(settingsRepositoryProvider),
  ).verse,
);

Future<void> _show(BuildContext context, Verse verse) => showDialog<void>(
  context: context,
  builder: (_) => _VerseOfTheDayDialog(verse),
);

class _VerseOfTheDayDialog extends ConsumerWidget {
  const _VerseOfTheDayDialog(this.verse);

  final Verse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.watch(selectedSourceProvider(ContentKind.translation));
    final translation = contentToPlainText(
      ref.watch(contentProvider).text(source, verse),
    );
    return AlertDialog(
      title: Text(context.l10n.verseOfTheDay),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          VerseText(verse),
          Text(
            translation,
            textAlign: TextAlign.center,
            textDirection: isRtl(translation)
                ? TextDirection.rtl
                : TextDirection.ltr,
          ),
          Text(
            verseReference(ref, verse),
            textAlign: TextAlign.center,
            style: context.textTheme.labelLarge?.copyWith(
              color: context.colors.primary,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).closeButtonLabel),
        ),
        FilledButton(
          onPressed: () {
            ref.read(currentVerseProvider.notifier).goTo(verse);
            Navigator.pop(context);
          },
          child: Text(context.l10n.goToVerse),
        ),
      ],
    );
  }
}
