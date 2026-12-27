import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'verse.dart';

@immutable
class Reciter {
  const Reciter({
    required this.id,
    required this.name,
    required this.directory,
    required this.basmalahFile,
    required this.baseUrl,
    required this.urlsByVerseId,
  });

  final String id;

  /// English name, translated through [Catalog.localizedName].
  final String name;

  /// Name of the directory that holds the downloaded recitation.
  final String directory;
  final String basmalahFile;
  final String baseUrl;

  /// Whether remote files are named after the verse id instead of its surah
  /// and number.
  final bool urlsByVerseId;

  Uri urlOf(Verse verse) =>
      Uri.parse('$baseUrl${urlsByVerseId ? verse.id : verse.fileName}.mp3');

  @override
  bool operator ==(Object other) => other is Reciter && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

enum ContentKind {
  tafsir('tafasir'),
  translation('translations');

  const ContentKind(this.directory);

  final String directory;
}

/// A tafsir or translation database.
@immutable
class ContentSource {
  const ContentSource({
    required this.kind,
    required this.id,
    required this.name,
    required this.file,
    required this.isBundled,
    required this.isPlainText,
  });

  final ContentKind kind;
  final String id;
  final String name;
  final String file;

  /// Whether the database is shipped with the app rather than downloaded.
  final bool isBundled;

  /// Whether the content is plain text rather than HTML.
  final bool isPlainText;

  Uri get url => Uri.parse(
    'https://github.com/0xzer0x/quran-companion-extras/raw/main/'
    '${kind.directory}/$file',
  );

  @override
  bool operator ==(Object other) =>
      other is ContentSource && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

/// The reciters, tafasir and translations supported by the app.
class Catalog {
  Catalog({
    required this.reciters,
    required this.tafasir,
    required this.translations,
    this.names = const {},
  });

  factory Catalog.parse({
    required String recitersXml,
    required String filesXml,
    required Map<String, dynamic> names,
  }) {
    final files = XmlDocument.parse(filesXml);

    List<ContentSource> sources(ContentKind kind) => [
      for (final element in files.findAllElements(kind.name))
        ContentSource(
          kind: kind,
          id: element.getAttribute('file')!.replaceFirst('.db', ''),
          name: element.getAttribute('name')!,
          file: element.getAttribute('file')!,
          isBundled: element.getAttribute('extra') == '0',
          isPlainText:
              kind == ContentKind.translation ||
              element.getAttribute('text') == '1',
        ),
    ];

    return Catalog(
      reciters: [
        for (final element in XmlDocument.parse(
          recitersXml,
        ).findAllElements('reciter'))
          Reciter(
            id: element.getAttribute('id')!,
            name: element.getAttribute('display')!,
            directory: element.getAttribute('dirname')!,
            basmalahFile: element.getAttribute('basmallah')!,
            baseUrl: element.getAttribute('url')!,
            urlsByVerseId: element.getAttribute('downloadById') == '1',
          ),
      ],
      tafasir: sources(ContentKind.tafsir),
      translations: sources(ContentKind.translation),
      names: {
        for (final MapEntry(:key, :value) in names.entries)
          key: (value as Map).cast<String, String>(),
      },
    );
  }

  final List<Reciter> reciters;
  final List<ContentSource> tafasir;
  final List<ContentSource> translations;

  /// Translated names, by language code and then by English name.
  final Map<String, Map<String, String>> names;

  Reciter reciter(String id) =>
      reciters.firstWhere((r) => r.id == id, orElse: () => reciters.first);

  List<ContentSource> sources(ContentKind kind) =>
      kind == ContentKind.tafsir ? tafasir : translations;

  ContentSource source(ContentKind kind, String id) {
    final all = sources(kind);
    return all.firstWhere(
      (s) => s.id == id,
      orElse: () => all.firstWhere((s) => s.isBundled),
    );
  }

  String localizedName(String name, String languageCode) =>
      names[languageCode]?[name] ?? name;
}
