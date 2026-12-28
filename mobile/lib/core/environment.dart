import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../data/app_paths.dart';
import '../data/catalog.dart';
import '../data/content_repository.dart';
import '../data/glyph_repository.dart';
import '../data/quran_repository.dart';

/// What has to be loaded before the first frame of the app.
class AppEnvironment {
  AppEnvironment({
    required this.paths,
    required this.catalog,
    required this.version,
  }) {
    Database open(String name) =>
        sqlite3.open(p.join(paths.databases, name), mode: OpenMode.readOnly);

    quran = QuranRepository(open('quran.db'));
    glyphs = GlyphRepository(open('glyphs.db'));
    content = ContentRepository(paths, open('betaqat.db'));
    userDatabase = sqlite3.open(paths.userDatabase);
  }

  final AppPaths paths;
  final Catalog catalog;
  final String version;

  late final QuranRepository quran;
  late final GlyphRepository glyphs;
  late final ContentRepository content;
  late final Database userDatabase;

  static Future<AppEnvironment> load({required String version}) async {
    final paths = AppPaths(
      support: await getApplicationSupportDirectory(),
      cache: await getTemporaryDirectory(),
    );
    await installDatabases(paths, version: version);
    return AppEnvironment(
      paths: paths,
      catalog: await loadCatalog(),
      version: version,
    );
  }

  static Future<Catalog> loadCatalog() async => Catalog.parse(
    recitersXml: await rootBundle.loadString('assets/data/reciters.xml'),
    filesXml: await rootBundle.loadString('assets/data/files.xml'),
    names: jsonDecode(
      await rootBundle.loadString('assets/data/content_names.json'),
    ) as Map<String, dynamic>,
  );

  /// SQLite needs actual files, so the bundled databases are copied out of the
  /// APK the first time that each [version] of the app runs.
  static Future<void> installDatabases(
    AppPaths paths, {
    required String version,
  }) async {
    final marker = File(p.join(paths.databases, '.version'));
    if (marker.existsSync() && marker.readAsStringSync() == version) return;

    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    const prefix = 'assets/db/';
    for (final asset in manifest.listAssets()) {
      if (!asset.startsWith(prefix)) continue;
      final data = await rootBundle.load(asset);
      final file = File(
        p.join(paths.databases, asset.substring(prefix.length)),
      );
      await file.parent.create(recursive: true);
      await file.writeAsBytes(Uint8List.sublistView(data), flush: true);
    }
    await marker.writeAsString(version, flush: true);
  }
}
