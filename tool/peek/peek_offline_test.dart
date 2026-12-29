import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/services/audio.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';

/// A recitation brought to the phone is heard with no network at all, whoever the reciter is and whether or
/// not its ayah times were kept with it.
class _Player extends AudioPlayerPlatform {
  _Player(super.id);
  final _c = StreamController<PlaybackEventMessage>.broadcast();
  static final List<String> loaded = [];
  void _say() => _c.add(PlaybackEventMessage(
      processingState: ProcessingStateMessage.ready, updateTime: DateTime.now(), updatePosition: Duration.zero, bufferedPosition: Duration.zero, duration: const Duration(minutes: 1), icyMetadata: null, currentIndex: 0, androidAudioSessionId: null));
  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _c.stream;
  @override
  Future<LoadResponse> load(LoadRequest r) async {
    final u = RegExp(r'(file|https?)://[^,}\s"]+').firstMatch(jsonEncode(r.audioSourceMessage.toMap()))?.group(0) ?? '';
    loaded.add(u);
    if (!u.startsWith('file:')) throw PlatformException(code: '0', message: 'Source error');
    _say();
    return LoadResponse(duration: const Duration(minutes: 1));
  }

  @override
  Future<PlayResponse> play(PlayRequest r) async => PlayResponse();
  @override
  Future<PauseResponse> pause(PauseRequest r) async => PauseResponse();
  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest r) async => SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest r) async => SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest r) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest r) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest r) async => SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest r) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(SetShuffleOrderRequest r) async => SetShuffleOrderResponse();
  @override
  Future<SeekResponse> seek(SeekRequest r) async => SeekResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(SetAndroidAudioAttributesRequest r) async => SetAndroidAudioAttributesResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest r) async => DisposeResponse();
}

class _Just extends JustAudioPlatform {
  @override
  Future<AudioPlayerPlatform> init(InitRequest r) async => _Player(r.id);
  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest r) async => DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(DisposeAllPlayersRequest r) async => DisposeAllPlayersResponse();
}

/// No network: nothing connects and no name is found.
base class _Away extends IOOverrides {
  @override
  Future<Socket> socketConnect(host, int port, {sourceAddress, int sourcePort = 0, Duration? timeout}) => throw const SocketException('away');
}

class _NoHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? c) => throw const SocketException('away');
}

void main() {
  test('what is on the phone is heard with no network', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'hajuri78': true});
    final dir = Directory.systemTemp.createTempSync('aud');
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel == 'plugins.flutter.io/path_provider') return Future.value(const StandardMethodCodec().encodeSuccessEnvelope(dir.path));
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    JustAudioPlatform.instance = _Just();
    await AppSettings.I.init();
    try {
      await UserStore.I.init();
    } catch (_) {}
    await QuranData.I.load();
    HttpOverrides.global = _NoHttp();
    IOOverrides.global = _Away();
    await Reciters.I.init();
    final a = AudioCtl.I;
    await a.init();
    AppSettings.I.setNum('listenWayFixed', 1);
    void put(String p) => File(p)
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(4096, 1));

    const timed = Reciter('tm:102', 'ماهر المعيقلي', RecKind.timed, 'https://server12.mp3quran.net/maher/', sub: 'مرتل', readId: 102);
    Reciters.I.timed = [timed];
    final byAyah = Reciters.I.perAyah.firstWhere((r) => Reciters.I.timedFor(r) != null);
    final whole = Reciters.I.everything.where((r) => !r.timed && !r.perAyah).cast<Reciter?>().firstWhere((r) => r!.hasSurah(112), orElse: () => null);

    Future<void> hear(Reciter r, String name, {bool light = false}) async {
      _Player.loaded.clear();
      Reciters.I.select(r.id);
      await a.playSurah(112);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(a.error, isNull, reason: name);
      expect(a.active, isTrue, reason: name);
      expect(_Player.loaded.last, startsWith('file:'), reason: '$name ${_Player.loaded}');
      expect(a.nowSurah, 112, reason: name);
      if (light) expect(a.currentG, isNotNull, reason: name);
      debugPrint('$name: ${_Player.loaded.last.split('/audio/').last}');
    }

    // a whole surah with ayah times, brought by an older version that did not keep them
    put(a.localSurah(timed, 112));
    await hear(timed, 'timed, no times kept');
    // and with them
    File('${dir.path}/timing_${timed.id.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_')}_112.json')
        .writeAsStringSync(jsonEncode([for (var k = 0; k < 5; k++) {'ayah': k, 'start_time': k * 1000, 'end_time': k * 1000 + 999}]));
    await hear(timed, 'timed, times kept', light: true);
    // a reciter kept ayah by ayah, whose continuous twin is not on the phone
    for (final (s, n) in [(1, 1), (112, 4)]) {
      for (var k = 1; k <= n; k++) {
        put(a.localAyah(byAyah, s, k));
      }
    }
    File(a.localSurah(Reciters.I.timedFor(byAyah)!, 112)).existsSync() ? File(a.localSurah(Reciters.I.timedFor(byAyah)!, 112)).deleteSync() : null;
    await hear(byAyah, 'ayah by ayah', light: true);
    if (whole != null) {
      put(a.localSurah(whole, 112));
      await hear(whole, 'whole surah');
    }
    // nothing on the phone: the reason is said, and nothing seems to play
    Reciters.I.select(timed.id);
    await a.playSurah(113);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(a.active, isFalse);
    expect(a.error, isNotNull);
    debugPrint('not on the phone: ${a.error}');
  });
}
