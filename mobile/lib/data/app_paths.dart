import 'dart:io';

import 'package:path/path.dart' as p;

import 'catalog.dart';
import 'verse.dart';

/// Locations of the files managed by the app.
class AppPaths {
  const AppPaths({required this.support, required this.cache});

  /// Persistent, app-private directory.
  final Directory support;

  /// Directory that the system may empty at any time.
  final Directory cache;

  String get databases => p.join(support.path, 'db');
  String get userDatabase => p.join(support.path, 'bookmarks.db');
  String get downloads => p.join(support.path, 'downloads');

  File recitation(Reciter reciter, Verse verse) => File(
    p.join(
      downloads,
      'recitations',
      reciter.directory,
      '${verse.fileName}.mp3',
    ),
  );

  File cachedRecitation(Reciter reciter, Verse verse) => File(
    p.join(cache.path, 'recitations', reciter.id, '${verse.fileName}.mp3'),
  );

  File content(ContentSource source) => File(
    p.join(
      source.isBundled ? databases : downloads,
      source.kind.directory,
      source.file,
    ),
  );

  /// A page font of the second version of the QCF fonts.
  File qcfV2Font(int page) =>
      File(p.join(downloads, 'QCFV2', 'QCF2${'$page'.padLeft(3, '0')}.ttf'));
}
