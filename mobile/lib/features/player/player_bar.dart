import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/playback_controller.dart';
import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/catalog.dart';
import 'repeat_sheet.dart';

const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

String _speedLabel(double speed) =>
    '${speed.toString().replaceFirst(RegExp(r'\.0$'), '')}×';

/// The controls of the recitation.
class PlayerBar extends ConsumerWidget {
  const PlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(playbackProvider);
    final player = ref.read(playbackProvider.notifier);
    final reciter = ref.watch(reciterProvider);
    final speed = ref.watch(settingsProvider.select((s) => s.playbackSpeed));

    return Material(
      color: context.colors.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (state.isActive) const _SeekBar() else const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        icon: const Icon(Icons.person_outline),
                        label: Text(
                          ref.watch(localizedNameProvider)(reciter.name),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                        ),
                        onPressed: () => _selectReciter(context),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '${l10n.previous} (${l10n.verse})',
                    icon: const Icon(Icons.skip_previous),
                    onPressed: player.previous,
                  ),
                  IconButton.filled(
                    tooltip: state.isPlaying ? l10n.pause : l10n.play,
                    icon: state.isPlaying && state.isBuffering
                        ? SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: context.colors.onPrimary,
                            ),
                          )
                        : Icon(
                            state.isPlaying ? Icons.pause : Icons.play_arrow,
                          ),
                    onPressed: player.togglePlaying,
                  ),
                  IconButton(
                    tooltip: '${l10n.next} (${l10n.verse})',
                    icon: const Icon(Icons.skip_next),
                    onPressed: player.next,
                  ),
                  if (state.isActive)
                    IconButton(
                      tooltip: l10n.stop,
                      icon: const Icon(Icons.stop),
                      onPressed: player.stop,
                    ),
                  IconButton(
                    tooltip: l10n.repeat,
                    isSelected: state.repeat != null,
                    icon: const Icon(Icons.repeat),
                    onPressed: () => showRepeatSheet(context),
                  ),
                  PopupMenuButton<double>(
                    tooltip: l10n.playbackSpeed,
                    initialValue: speed,
                    onSelected: (value) => ref
                        .read(settingsProvider.notifier)
                        .update((s) => s.copyWith(playbackSpeed: value)),
                    itemBuilder: (_) => [
                      for (final value in _speeds)
                        PopupMenuItem(
                          value: value,
                          child: Text(_speedLabel(value)),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        _speedLabel(speed),
                        style: context.textTheme.labelLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectReciter(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.95,
          builder: (_, controller) => _ReciterList(controller),
        ),
      );
}

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar();

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  /// The position under the finger of the user, in milliseconds.
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final position = ref.watch(playbackPositionProvider).value;
    final duration = ref.watch(playbackDurationProvider).value;
    final max = (duration?.inMilliseconds ?? 0).toDouble();
    final value = _dragged ?? (position?.inMilliseconds ?? 0).toDouble();

    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
      ),
      child: SizedBox(
        height: 24,
        child: Slider(
          max: max > 0 ? max : 1,
          value: max > 0 ? value.clamp(0, max) : 0,
          onChanged: max > 0
              ? (value) => setState(() => _dragged = value)
              : null,
          onChangeEnd: (value) {
            setState(() => _dragged = null);
            ref
                .read(playbackProvider.notifier)
                .seek(Duration(milliseconds: value.round()));
          },
        ),
      ),
    );
  }
}

/// The reciters, sorted by their name in the language of the app.
final sortedRecitersProvider = Provider<List<Reciter>>((ref) {
  final nameOf = ref.watch(localizedNameProvider);
  return [...ref.watch(catalogProvider).reciters]
    ..sort((a, b) => nameOf(a.name).compareTo(nameOf(b.name)));
});

class _ReciterList extends ConsumerWidget {
  const _ReciterList(this.controller);

  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(reciterProvider);
    final nameOf = ref.watch(localizedNameProvider);
    return ListView(
      controller: controller,
      children: [
        for (final reciter in ref.watch(sortedRecitersProvider))
          ListTile(
            title: Text(nameOf(reciter.name)),
            selected: reciter == selected,
            trailing: reciter == selected ? const Icon(Icons.check) : null,
            onTap: () {
              ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(reciterId: reciter.id));
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
