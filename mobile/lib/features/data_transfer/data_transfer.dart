import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/user_data_transfer.dart';

/// Imports bookmarks, khatmahs and thoughts from a file.
Future<void> importUserData(BuildContext context) async {
  final container = ProviderScope.containerOf(context);
  final l10n = context.l10n;
  try {
    // Some file managers do not know the type of JSON files, so any is allowed.
    final file = await FilePicker.pickFile();
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final (:data, :sections) = UserDataTransfer.parse(utf8.decode(bytes));
    if (!context.mounted) return;

    final selected = await _selectSections(context, sections);
    if (selected == null || selected.isEmpty) return;
    UserDataTransfer(container.read(userDataProvider)).import(data, selected);
    container.read(bookmarksProvider.notifier).reload();
    container.read(khatmahsProvider.notifier).reload();
    if (context.mounted) context.showMessage(l10n.importDone);
  } on FormatException catch (error) {
    if (context.mounted) {
      context.showMessage('${l10n.importError}: ${error.message}');
    }
  } on PlatformException catch (error) {
    if (context.mounted) {
      context.showMessage('${l10n.importError}: ${error.message}');
    }
  }
}

/// Exports bookmarks, khatmahs and thoughts to a file.
Future<void> exportUserData(BuildContext context) async {
  final container = ProviderScope.containerOf(context);
  final l10n = context.l10n;
  final selected = await _selectSections(
    context,
    UserDataSection.values.toSet(),
  );
  if (selected == null || selected.isEmpty) return;
  try {
    final json = UserDataTransfer(container.read(userDataProvider))
        .export(selected);
    final saved = await FilePicker.saveFile(
      fileName: 'quran-companion.json',
      bytes: utf8.encode(json),
      mimeType: 'application/json',
    );
    if (saved != null && context.mounted) context.showMessage(l10n.exportDone);
  } on PlatformException catch (error) {
    if (context.mounted) {
      context.showMessage('${l10n.exportError}: ${error.message}');
    }
  }
}

Future<Set<UserDataSection>?> _selectSections(
  BuildContext context,
  Set<UserDataSection> available,
) => showDialog<Set<UserDataSection>>(
  context: context,
  builder: (_) => _SectionsDialog(available),
);

class _SectionsDialog extends StatefulWidget {
  const _SectionsDialog(this.available);

  final Set<UserDataSection> available;

  @override
  State<_SectionsDialog> createState() => _SectionsDialogState();
}

class _SectionsDialogState extends State<_SectionsDialog> {
  late final _selected = {...widget.available};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.dataSelection),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final section in UserDataSection.values)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(switch (section) {
                UserDataSection.bookmarks => l10n.bookmarks,
                UserDataSection.khatmah => l10n.khatmah,
                UserDataSection.thoughts => l10n.thoughts,
              }),
              value: _selected.contains(section),
              onChanged: widget.available.contains(section)
                  ? (checked) => setState(
                      () => checked!
                          ? _selected.add(section)
                          : _selected.remove(section),
                    )
                  : null,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.pop(context, _selected),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
