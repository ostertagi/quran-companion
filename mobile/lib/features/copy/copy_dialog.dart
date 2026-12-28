import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/verse.dart';
import '../../widgets/verse_fields.dart';
import '../reader/verse_actions.dart';

/// Copies a range of verses of the current surah.
///
/// [context] is the one of the screen below, which confirms the copy.
Future<void> showCopyDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => _CopyDialog(screenContext: context),
);

class _CopyDialog extends ConsumerStatefulWidget {
  const _CopyDialog({required this.screenContext});

  final BuildContext screenContext;

  @override
  ConsumerState<_CopyDialog> createState() => _CopyDialogState();
}

class _CopyDialogState extends ConsumerState<_CopyDialog> {
  late final int _surah = ref.read(currentVerseProvider).surah;
  late int _start = ref.read(currentVerseProvider).orFirst.number;
  late int _end = _start;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isValid = _start <= _end;
    return AlertDialog(
      title: Text(l10n.advancedCopy),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(ref.watch(surahNamesProvider)[_surah - 1]),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: VerseNumberField(
                  label: l10n.fromLabel,
                  surah: _surah,
                  value: _start,
                  onChanged: (number) => setState(() => _start = number),
                ),
              ),
              Expanded(
                child: VerseNumberField(
                  label: l10n.toLabel,
                  surah: _surah,
                  value: _end,
                  onChanged: (number) => setState(() => _end = number),
                ),
              ),
            ],
          ),
          if (!isValid)
            Text(
              l10n.invalidRange,
              style: TextStyle(color: context.colors.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: isValid
              ? () {
                  copyVerses(
                    widget.screenContext,
                    ref,
                    Verse(_surah, _start),
                    Verse(_surah, _end),
                  );
                  Navigator.pop(context);
                }
              : null,
          child: Text(MaterialLocalizations.of(context).copyButtonLabel),
        ),
      ],
    );
  }
}
