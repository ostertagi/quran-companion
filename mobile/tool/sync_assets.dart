// Copies the content shared with the desktop application into `mobile/assets`.
//
// The databases, fonts and recitation metadata live at the root of the
// repository and stay the single source of truth: `mobile/assets` is
// git-ignored and has to be regenerated whenever that content changes.
//
// Usage, from the `mobile` directory: dart run tool/sync_assets.dart
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

const _languages = ['ar', 'tr', 'ru', 'id', 'es'];

/// Repository path (file or directory) -> path inside `mobile/assets`.
const _copies = {
  'assets/quran.db': 'db/quran.db',
  'assets/glyphs.db': 'db/glyphs.db',
  'assets/betaqat.db': 'db/betaqat.db',
  'assets/tafasir': 'db/tafasir',
  'assets/translations': 'db/translations',
  'assets/fonts': 'fonts',
  'bismillah': 'bismillah',
  'resources/basmalah.png': 'images/basmalah.png',
  'resources/sura_box.png': 'images/sura_box.png',
  'dist/xdg/logo256.png': 'images/logo.png',
  'resources/reciters.xml': 'data/reciters.xml',
  'resources/files.xml': 'data/files.xml',
};

void main() {
  final mobile = p.dirname(p.dirname(p.fromUri(Platform.script)));
  final root = p.dirname(mobile);
  final target = p.join(mobile, 'assets');

  var copied = 0;
  _copies.forEach((from, to) {
    final source = p.join(root, from);
    if (FileSystemEntity.isDirectorySync(source)) {
      for (final file in Directory(
        source,
      ).listSync(recursive: true).whereType<File>()) {
        final relative = p.relative(file.path, from: source);
        copied += _copyIfChanged(file, p.join(target, to, relative));
      }
    } else {
      copied += _copyIfChanged(File(source), p.join(target, to));
    }
  });

  final names = File(p.join(target, 'data', 'content_names.json'))
    ..createSync(recursive: true);
  names.writeAsStringSync(jsonEncode(_contentNames(root)));

  stdout.writeln('Assets are up to date ($copied files copied).');
}

int _copyIfChanged(File source, String destination) {
  final target = File(destination);
  final stat = source.statSync();
  if (target.existsSync() &&
      target.lengthSync() == stat.size &&
      !target.lastModifiedSync().isBefore(stat.modified)) {
    return 0;
  }
  target.parent.createSync(recursive: true);
  source.copySync(destination);
  return 1;
}

/// Reciter and tafsir names are translated in the Qt translation files, keyed
/// by their English name.
Map<String, Map<String, String>> _contentNames(String root) {
  final sources = {
    for (final file in ['reciters.xml', 'files.xml'])
      for (final element in XmlDocument.parse(
        File(p.join(root, 'resources', file)).readAsStringSync(),
      ).descendantElements)
        ?element.getAttribute('display') ?? element.getAttribute('name'),
  };

  return {
    for (final language in _languages)
      language: {
        for (final message in XmlDocument.parse(
          File(p.join(root, 'dist/translations/out/qc_$language.ts'))
              .readAsStringSync(),
        ).findAllElements('message'))
          if (sources.contains(message.getElement('source')?.innerText) &&
              (message.getElement('translation')?.innerText ?? '').isNotEmpty)
            message.getElement('source')!.innerText: message
                .getElement('translation')!
                .innerText,
      },
  };
}
