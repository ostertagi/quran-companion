import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/user_data_repository.dart';
import '../../data/verse.dart';
import '../../widgets/verse_card.dart';

/// The readings of the Quran in progress, each with its own position.
class KhatmahScreen extends ConsumerWidget {
  const KhatmahScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final activeId = ref.watch(settingsProvider.select((s) => s.khatmahId));
    final khatmahs = ref.watch(khatmahsProvider);
    String nameOf(Khatmah khatmah) =>
        khatmah.name.isEmpty ? l10n.defaultName : khatmah.name;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.khatmah)),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(l10n.newKhatmah),
        onPressed: () =>
            ref.read(khatmahsProvider.notifier).create(l10n.khatmahPrefix),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        children: [
          for (final khatmah in khatmahs)
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsetsDirectional.only(
                  start: 16,
                  end: 4,
                ),
                leading: Icon(
                  khatmah.id == activeId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: context.colors.primary,
                ),
                title: Text(nameOf(khatmah)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(verseReference(ref, khatmah.verse)),
                    LinearProgressIndicator(
                      value: khatmah.verse.id / verseCount,
                    ),
                  ],
                ),
                trailing: PopupMenuButton<VoidCallback>(
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: () =>
                          _rename(context, ref, khatmah.id, nameOf(khatmah)),
                      child: Text(l10n.rename),
                    ),
                    if (khatmah.id != activeId)
                      PopupMenuItem(
                        value: () => ref
                            .read(khatmahsProvider.notifier)
                            .remove(khatmah.id),
                        child: Text(l10n.remove),
                      ),
                  ],
                ),
                onTap: khatmah.id == activeId
                    ? () => Navigator.pop(context)
                    : () => ref
                          .read(khatmahsProvider.notifier)
                          .activate(khatmah.id),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    int id,
    String name,
  ) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(name),
    );
    if (newName == null || newName.isEmpty || !context.mounted) return;
    if (!ref.read(khatmahsProvider.notifier).rename(id, newName)) {
      context.showMessage(context.l10n.nameTaken);
    }
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.name);

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.khatmah),
    content: TextField(
      controller: _controller,
      autofocus: true,
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(MaterialLocalizations.of(context).okButtonLabel),
      ),
    ],
  );
}
