import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/playback_controller.dart';
import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/verse.dart';
import '../../widgets/verse_fields.dart';

/// Lets the user repeat a range of verses, for example to memorize it.
Future<void> showRepeatSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _RepeatSheet(),
    );

class _RepeatSheet extends ConsumerStatefulWidget {
  const _RepeatSheet();

  @override
  ConsumerState<_RepeatSheet> createState() => _RepeatSheetState();
}

class _RepeatSheetState extends ConsumerState<_RepeatSheet> {
  late Verse _start;
  late Verse _end;
  var _frequency = 1;
  var _repetitions = 1;
  var _pause = 0;

  @override
  void initState() {
    super.initState();
    final options = ref.read(playbackProvider).repeat;
    final current = ref.read(currentVerseProvider).orFirst;
    _start = options?.start ?? current;
    _end = options?.end ?? current;
    _frequency = options?.verseFrequency ?? 1;
    _repetitions = options?.repetitions ?? 1;
    _pause = options?.pause.inSeconds ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isRepeating = ref.watch(
      playbackProvider.select((s) => s.repeat != null),
    );
    final isValid = _start.compareTo(_end) <= 0;
    final player = ref.read(playbackProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Text(l10n.repeat, style: context.textTheme.titleLarge),
          VerseField(
            label: l10n.fromLabel,
            value: _start,
            onChanged: (verse) => setState(() {
              _start = verse;
              if (_end.compareTo(verse) < 0) _end = verse;
            }),
          ),
          VerseField(
            label: l10n.toLabel,
            value: _end,
            onChanged: (verse) => setState(() => _end = verse),
          ),
          if (!isValid)
            Text(
              l10n.endBeforeStart,
              style: TextStyle(color: context.colors.error),
            ),
          _Stepper(
            label: l10n.verseFrequency,
            value: _frequency,
            min: 1,
            onChanged: (value) => setState(() => _frequency = value),
          ),
          _Stepper(
            label: l10n.postVersePause,
            value: _pause,
            min: 0,
            onChanged: (value) => setState(() => _pause = value),
          ),
          _Stepper(
            label: l10n.repetitions,
            value: _repetitions,
            min: 1,
            onChanged: (value) => setState(() => _repetitions = value),
          ),
          Row(
            spacing: 12,
            children: [
              if (isRepeating)
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.stop),
                    label: Text(l10n.stop),
                    onPressed: () {
                      player.stop();
                      Navigator.pop(context);
                    },
                  ),
                ),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: Text(l10n.play),
                  onPressed: isValid
                      ? () {
                          player.repeat((
                            start: _start,
                            end: _end,
                            repetitions: _repetitions,
                            verseFrequency: _frequency,
                            pause: Duration(seconds: _pause),
                          ));
                          Navigator.pop(context);
                        }
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });

  static const _max = 99;

  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label)),
      IconButton.outlined(
        tooltip: '−1',
        icon: const Icon(Icons.remove),
        onPressed: value > min ? () => onChanged(value - 1) : null,
      ),
      SizedBox(
        width: 48,
        child: Text(
          '$value',
          textAlign: TextAlign.center,
          style: context.textTheme.titleMedium,
        ),
      ),
      IconButton.outlined(
        tooltip: '+1',
        icon: const Icon(Icons.add),
        onPressed: value < _max ? () => onChanged(value + 1) : null,
      ),
    ],
  );
}
