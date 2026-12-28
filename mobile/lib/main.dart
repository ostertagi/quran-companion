import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'app.dart';
import 'audio/just_audio_engine.dart';
import 'audio/playback_controller.dart';
import 'core/environment.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  try {
    final info = await PackageInfo.fromPlatform();
    final environment = await AppEnvironment.load(
      version: '${info.version}+${info.buildNumber}',
    );
    final engine = await JustAudioEngine.init(channelName: 'Quran Companion');
    runApp(
      ProviderScope(
        overrides: [
          environmentProvider.overrideWithValue(environment),
          audioEngineProvider.overrideWithValue(engine),
        ],
        child: const QuranCompanionApp(),
      ),
    );
  } on Object catch (error, stackTrace) {
    // Without this screen, the app would stay on its splash screen forever,
    // for example when the device has no space left for the databases.
    debugPrint('$error\n$stackTrace');
    runApp(_StartupErrorApp(error));
  }
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp(this.error);

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Text('Quran Companion could not start.\n\n$error'),
        ),
      ),
    ),
  );
}
