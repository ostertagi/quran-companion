import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_companion/core/environment.dart';
import 'package:quran_companion/data/app_paths.dart';

/// Loads the real content of the app, with an empty user database.
Future<AppEnvironment> loadTestEnvironment() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final directory = Directory.systemTemp.createTempSync('quran_companion');
  addTearDown(() => directory.deleteSync(recursive: true));

  final paths = AppPaths(
    support: Directory('${directory.path}/support'),
    cache: Directory('${directory.path}/cache'),
  );
  await AppEnvironment.installDatabases(paths, version: 'test');
  return AppEnvironment(
    paths: paths,
    catalog: await AppEnvironment.loadCatalog(),
    version: 'test',
  );
}

/// Loads the fonts of the app, as tests use a font with square glyphs otherwise.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final {'family': String family, 'fonts': List<dynamic> fonts}
      in manifest) {
    final loader = FontLoader(family);
    for (final {'asset': String asset} in fonts) {
      loader.addFont(rootBundle.load(Uri.decodeFull(asset)));
    }
    await loader.load();
  }
}
