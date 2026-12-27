import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/extensions.dart';
import '../core/providers.dart';
import '../data/verse.dart';

/// Selects the number of a verse of [surah].
class VerseNumberField extends StatelessWidget {
  const VerseNumberField({
    super.key,
    required this.label,
    required this.surah,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int surah;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
    // The field keeps its own value, so it is recreated to change it.
    key: ValueKey((surah, value)),
    initialValue: value,
    isExpanded: true,
    menuMaxHeight: 400,
    decoration: InputDecoration(labelText: label),
    items: [
      for (var number = 1; number <= surahVerseCounts[surah - 1]; number++)
        DropdownMenuItem(value: number, child: Text('$number')),
    ],
    onChanged: (number) => onChanged(number!),
  );
}

/// Selects any verse, by its surah and number.
class VerseField extends ConsumerWidget {
  const VerseField({
    super.key,
    this.label,
    required this.value,
    required this.onChanged,
  });

  final String? label;
  final Verse value;
  final ValueChanged<Verse> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    children: [
      Expanded(
        flex: 3,
        child: DropdownButtonFormField<int>(
          key: ValueKey(value.surah),
          initialValue: value.surah,
          isExpanded: true,
          menuMaxHeight: 400,
          decoration: InputDecoration(labelText: label ?? context.l10n.surah),
          items: [
            for (final (index, name) in ref.watch(surahNamesProvider).indexed)
              DropdownMenuItem(
                value: index + 1,
                child: Text(
                  '${index + 1}. $name',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (surah) => onChanged(Verse(surah!, 1)),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 2,
        child: VerseNumberField(
          label: context.l10n.verse,
          surah: value.surah,
          value: value.number,
          onChanged: (number) => onChanged(Verse(value.surah, number)),
        ),
      ),
    ],
  );
}
