import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/app_paths.dart';
import '../data/catalog.dart';
import '../data/verse.dart';

typedef RemoteFile = ({Uri url, File destination});

/// A set of files that the user downloads as a whole.
@immutable
sealed class DownloadJob {
  const DownloadJob();

  /// Identifies what is downloaded.
  String get id;

  List<RemoteFile> files(AppPaths paths);

  bool isInstalled(AppPaths paths) =>
      files(paths).every((file) => file.destination.existsSync());

  @override
  bool operator ==(Object other) => other is DownloadJob && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// The recitation of a surah.
class SurahJob extends DownloadJob {
  const SurahJob(this.reciter, this.surah);

  final Reciter reciter;
  final int surah;

  @override
  String get id => 'recitation/${reciter.id}/$surah';

  @override
  List<RemoteFile> files(AppPaths paths) => [
    for (var number = 1; number <= surahVerseCounts[surah - 1]; number++)
      (
        url: reciter.urlOf(Verse(surah, number)),
        destination: paths.recitation(reciter, Verse(surah, number)),
      ),
  ];
}

/// The database of a tafsir or translation.
class ContentJob extends DownloadJob {
  const ContentJob(this.source);

  final ContentSource source;

  @override
  String get id => '${source.kind.name}/${source.id}';

  @override
  List<RemoteFile> files(AppPaths paths) => [
    (url: source.url, destination: paths.content(source)),
  ];
}

/// The page fonts of the second version of the QCF fonts.
class QcfV2Job extends DownloadJob {
  const QcfV2Job();

  @override
  String get id => 'qcf/v2';

  @override
  List<RemoteFile> files(AppPaths paths) => [
    for (var page = 1; page <= pageCount; page++)
      (
        url: Uri.parse(
          'https://github.com/0xzer0x/quran-companion-extras/raw/main/'
          'QCFV2/QCF2${'$page'.padLeft(3, '0')}.ttf',
        ),
        destination: paths.qcfV2Font(page),
      ),
  ];
}
