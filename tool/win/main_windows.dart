import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'main.dart' as app;

/// The Windows version: the recitations are played through media_kit, then the app starts as usual.
Future<void> main() async {
  JustAudioMediaKit.ensureInitialized(windows: true);
  await app.main();
}
