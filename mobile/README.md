# Quran Companion for Android

A rewrite of the desktop application for Android, with [Flutter](https://flutter.dev)
and [Riverpod](https://riverpod.dev). It uses the same databases, fonts and
recitations as the desktop application, which stay at the root of the repository.

![The mushaf, the verse by verse view, the dark theme in Arabic and a tafsir](../screenshots/android.png)

## Build

It requires Flutter 3.50 or later, and the Android SDK.

```sh
cd mobile
dart run tool/sync_assets.dart  # Copies the content of the desktop app
flutter run
```

Run `tool/sync_assets.dart` again whenever the content at the root of the
repository changes. `flutter build apk --release` creates an APK that is signed
with the debug key: publishing the app requires
[a private one](https://docs.flutter.dev/deployment/android#sign-the-app).

## Check

```sh
dart format lib test tool
flutter analyze
flutter test
```

The tests use the actual content of the app, so they need its assets too.

## Structure

```
lib/
├── core/        Startup, theme, and the Riverpod providers of the app state
├── data/        Verses, SQLite repositories, settings, import and export
├── audio/       Playback logic, and the audio engine behind an interface
├── downloads/   Download queue for recitations, tafasir, translations and fonts
├── features/    One directory for each screen
├── widgets/     Widgets that several screens use
└── l10n/        Texts of the interface, one ARB file for each language
```

- `currentVerseProvider` is the only source of truth about the position in the
  Quran. The reader, the player and the active khatmah all follow it.
- `PlaybackController` asks a `PlaybackStrategy` which verse comes next, to either
  continue or repeat a range. Verses are read from the downloads, or streamed.
- Mushaf pages are drawn with the font of each page, which is loaded on demand.
- Bookmarks, khatmahs and thoughts are exported in the format of the desktop
  application, so they can be moved from one to the other.

## Differences with the desktop application

- Added: streaming of recitations, background playback with a notification,
  playback speed, and full screen reading.
- Left out, as they only make sense on a computer: keyboard shortcuts, the tray
  icon, the choice of an audio output or of a download directory, the volume
  slider, and the update checker.

## License

Like the original work by [0xzer0x](https://github.com/0xzer0x/quran-companion),
this modified version is under the [Waqf General Public License](../license-en.txt).
