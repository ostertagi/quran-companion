import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_companion/app.dart';
import 'package:quran_companion/audio/playback_controller.dart';
import 'package:quran_companion/core/environment.dart';
import 'package:quran_companion/core/providers.dart';
import 'package:quran_companion/data/verse.dart';
import 'package:quran_companion/features/reader/mushaf_page.dart';
import 'package:quran_companion/features/reader/verse_list_page.dart';

import '../fake_audio_engine.dart';
import '../helpers.dart';

void main() {
  setUpAll(loadAppFonts);

  late ProviderContainer container;
  late FakeAudioEngine engine;

  /// Lets the files be read, which the fake time of the tests does not do.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> openApp(
    WidgetTester tester, {
    Size size = const Size(400, 850),
    bool dailyVerse = false,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);

    late AppEnvironment environment;
    await tester.runAsync(
      () async => environment = await loadTestEnvironment(),
    );
    engine = FakeAudioEngine();
    container = ProviderContainer(
      overrides: [
        environmentProvider.overrideWithValue(environment),
        audioEngineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(languageCode: 'en', dailyVerse: dailyVerse));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const QuranCompanionApp(),
      ),
    );
    await settle(tester);
  }

  Verse current() => container.read(currentVerseProvider);

  testWidgets('swiping to the right opens the next page', (tester) async {
    await openApp(tester);
    expect(find.text('Page 1 · Juz 1'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await settle(tester);
    expect(find.text('Page 2 · Juz 1'), findsOneWidget);
    expect(current(), const Verse(2, 1));
  });

  testWidgets('the recitation goes on when browsing other pages', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settle(tester);
    expect(engine.isPlaying, isTrue);
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await settle(tester);
    expect(current(), Verse.first);

    engine.completeClip();
    await settle(tester);
    expect(current(), const Verse(1, 2));
    expect(find.text('Page 2 · Juz 1'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.my_location));
    await settle(tester);
    expect(find.text('Page 1 · Juz 1'), findsOneWidget);
  });

  testWidgets('a jump shows the page of the verse', (tester) async {
    await openApp(tester);
    container.read(currentVerseProvider.notifier).goToSurah(114);
    await settle(tester);
    expect(find.text('Page 604 · Juz 30'), findsOneWidget);
  });

  testWidgets('verses can be read one by one', (tester) async {
    await openApp(tester);
    expect(find.byType(MushafPage), findsOneWidget);
    await tester.tap(find.byTooltip('Verse by verse'));
    await settle(tester);
    expect(find.byType(MushafPage), findsNothing);
    expect(find.byType(VerseListPage), findsOneWidget);
    expect(find.textContaining('Lord of all worlds'), findsOneWidget);
  });

  testWidgets('wide screens display a page next to its verses', (tester) async {
    await openApp(tester, size: const Size(1200, 800));
    expect(find.byType(MushafPage), findsOneWidget);
    expect(find.byType(VerseListPage), findsOneWidget);
  });

  testWidgets('the verse of the day is shown once a day', (tester) async {
    await openApp(tester, dailyVerse: true);
    expect(find.text('Verse of the day'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await settle(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const QuranCompanionApp(),
      ),
    );
    await settle(tester);
    expect(find.text('Verse of the day'), findsNothing);
  });

  testWidgets('the interface follows the language', (tester) async {
    await openApp(tester);
    container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(languageCode: 'ar'));
    await settle(tester);
    expect(find.textContaining('الصفحة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(AppBar))),
      TextDirection.rtl,
    );
  });
}
