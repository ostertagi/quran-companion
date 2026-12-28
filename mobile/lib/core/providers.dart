import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_paths.dart';
import '../data/catalog.dart';
import '../data/content_repository.dart';
import '../data/glyph_repository.dart';
import '../data/quran_repository.dart';
import '../data/settings.dart';
import '../data/settings_repository.dart';
import '../data/user_data_repository.dart';
import '../data/verse.dart';
import '../downloads/download_job.dart';
import 'environment.dart';

/// Overridden with the loaded environment when the app starts.
final environmentProvider = Provider<AppEnvironment>(
  (ref) => throw UnimplementedError('environmentProvider is not overridden'),
);

final pathsProvider = Provider<AppPaths>(
  (ref) => ref.watch(environmentProvider).paths,
);

final catalogProvider = Provider<Catalog>(
  (ref) => ref.watch(environmentProvider).catalog,
);

final quranProvider = Provider<QuranRepository>(
  (ref) => ref.watch(environmentProvider).quran,
);

final glyphsProvider = Provider<GlyphRepository>(
  (ref) => ref.watch(environmentProvider).glyphs,
);

final contentProvider = Provider<ContentRepository>(
  (ref) => ref.watch(environmentProvider).content,
);

final userDataProvider = Provider<UserDataRepository>((ref) {
  final quran = ref.watch(quranProvider);
  return UserDataRepository(
    ref.watch(environmentProvider).userDatabase,
    pageOf: (verse) =>
        quran.pageOf(verse, ref.read(settingsProvider).qcfVersion),
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(environmentProvider).userDatabase),
);

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

class SettingsController extends Notifier<Settings> {
  @override
  Settings build() {
    final settings = Settings.fromMap(
      ref.watch(settingsRepositoryProvider).load(),
      systemLanguage: PlatformDispatcher.instance.locale.languageCode,
      systemDark:
          PlatformDispatcher.instance.platformBrightness == Brightness.dark,
    );
    // The app is unusable if the selected page font has disappeared.
    final isFontMissing =
        settings.qcfVersion == QcfVersion.v2 &&
        !const QcfV2Job().isInstalled(ref.watch(pathsProvider));
    return isFontMissing
        ? settings.copyWith(qcfVersion: QcfVersion.v1)
        : settings;
  }

  void update(Settings Function(Settings settings) change) {
    final before = state.toMap();
    state = change(state);
    for (final MapEntry(:key, :value) in state.toMap().entries) {
      if (before[key] != value) {
        ref.read(settingsRepositoryProvider).save(key, value);
      }
    }
  }
}

/// The verse that is being read or recited. All navigation goes through it.
final currentVerseProvider = NotifierProvider<CurrentVerse, Verse>(
  CurrentVerse.new,
);

class CurrentVerse extends Notifier<Verse> {
  @override
  Verse build() {
    final khatmahs = ref.read(khatmahsProvider);
    final active = ref.read(settingsProvider).khatmahId;
    return khatmahs.firstWhere((k) => k.id == active).verse;
  }

  /// Moves to [verse] and saves it as the position of the active khatmah.
  ///
  /// [isAutomatic] tells that playback has reached the verse by itself, in which
  /// case the reader does not leave the page that the user is looking at.
  void goTo(Verse verse, {bool isAutomatic = false}) {
    state = verse;
    ref.read(khatmahsProvider.notifier).moveActive(verse);
    if (!isAutomatic) ref.read(jumpsProvider.notifier).increment();
  }

  void goToSurah(int surah) => goTo(Verse.startOf(surah));

  void goToJuz(int juz) => goTo(ref.read(quranProvider).startOfJuz(juz));

  void goToPage(int page) => goTo(firstOf(page));

  void next() {
    if (state.next case final verse?) goTo(verse);
  }

  void previous() {
    if (state.previous case final verse?) goTo(verse);
  }

  Verse firstOf(int page) => ref
      .read(quranProvider)
      .versesOf(page, ref.read(settingsProvider).qcfVersion)
      .first;
}

/// Counts the navigations requested by the user, which the reader has to show.
final jumpsProvider = NotifierProvider<Counter, int>(Counter.new);

/// The mushaf page of the current verse.
final currentPageProvider = Provider<int>(
  (ref) => ref
      .watch(quranProvider)
      .pageOf(
        ref.watch(currentVerseProvider),
        ref.watch(settingsProvider.select((s) => s.qcfVersion)),
      ),
);

final khatmahsProvider = NotifierProvider<Khatmahs, List<Khatmah>>(
  Khatmahs.new,
);

/// All khatmahs. There is always at least one, the active one.
class Khatmahs extends Notifier<List<Khatmah>> {
  UserDataRepository get _data => ref.read(userDataProvider);

  int get _activeId => ref.read(settingsProvider).khatmahId;

  @override
  List<Khatmah> build() {
    final data = ref.watch(userDataProvider);
    final active = ref.read(settingsProvider).khatmahId;
    if (!data.khatmahs().any((k) => k.id == active)) {
      data.addKhatmah(active == 0 ? '' : '$active', Verse.first, id: active);
    }
    return data.khatmahs();
  }

  void reload() => state = _data.khatmahs();

  /// Saves [verse] as the position of the active khatmah.
  void moveActive(Verse verse) {
    _data.moveKhatmah(_activeId, verse);
    state = [
      for (final khatmah in state)
        khatmah.id == _activeId
            ? Khatmah(id: khatmah.id, name: khatmah.name, verse: verse)
            : khatmah,
    ];
  }

  /// Creates a khatmah at the current verse, named after its id.
  void create(String namePrefix) {
    final id = _data.addKhatmah('', ref.read(currentVerseProvider));
    var name = '$namePrefix $id';
    while (!_data.renameKhatmah(id, name)) {
      name = '$name*';
    }
    reload();
  }

  bool rename(int id, String name) {
    final renamed = _data.renameKhatmah(id, name);
    if (renamed) reload();
    return renamed;
  }

  void remove(int id) {
    if (id == _activeId) return;
    _data.removeKhatmah(id);
    reload();
  }

  /// Makes a khatmah active and goes to its position.
  void activate(int id) {
    ref
        .read(settingsProvider.notifier)
        .update((settings) => settings.copyWith(khatmahId: id));
    ref
        .read(currentVerseProvider.notifier)
        .goTo(state.firstWhere((k) => k.id == id).verse);
  }
}

final bookmarksProvider = NotifierProvider<Bookmarks, List<Verse>>(
  Bookmarks.new,
);

/// The bookmarked verses, in the order of the Quran.
class Bookmarks extends Notifier<List<Verse>> {
  @override
  List<Verse> build() => ref.watch(userDataProvider).bookmarks();

  void reload() => state = ref.read(userDataProvider).bookmarks();

  /// Adds or removes [verse], and returns whether it is now bookmarked.
  bool toggle(Verse verse) {
    final add = !state.contains(verse);
    final data = ref.read(userDataProvider);
    add ? data.addBookmark(verse) : data.removeBookmark(verse);
    reload();
    return add;
  }
}

/// Incremented whenever files are downloaded or deleted, to refresh what
/// depends on them.
final filesRevisionProvider = NotifierProvider<Counter, int>(Counter.new);

class Counter extends Notifier<int> {
  @override
  int build() => 0;

  void increment() => state++;
}

/// The tafasir or translations that can be read without a download.
final installedSourcesProvider =
    Provider.family<List<ContentSource>, ContentKind>((ref, kind) {
      ref.watch(filesRevisionProvider);
      final content = ref.watch(contentProvider);
      return ref
          .watch(catalogProvider)
          .sources(kind)
          .where(content.isInstalled)
          .toList();
    });

/// The selected tafsir or translation.
final selectedSourceProvider = Provider.family<ContentSource, ContentKind>((
  ref,
  kind,
) {
  final id = ref.watch(
    settingsProvider.select(
      (s) => kind == ContentKind.tafsir ? s.tafsirId : s.translationId,
    ),
  );
  final selected = ref.watch(catalogProvider).source(kind, id);
  final installed = ref.watch(installedSourcesProvider(kind));
  return installed.contains(selected)
      ? selected
      : installed.firstWhere((source) => source.isBundled);
});

/// Translates the names of reciters and tafasir to the language of the app.
final localizedNameProvider = Provider<String Function(String name)>((ref) {
  final language = ref.watch(settingsProvider.select((s) => s.languageCode));
  final catalog = ref.watch(catalogProvider);
  return (name) => catalog.localizedName(name, language);
});

/// Names of the surahs in the language of the app.
final surahNamesProvider = Provider<List<String>>((ref) {
  final arabic = ref.watch(settingsProvider.select((s) => s.isArabic));
  final quran = ref.watch(quranProvider);
  return arabic ? quran.surahNamesAr : quran.surahNamesEn;
});
