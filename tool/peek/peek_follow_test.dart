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

/// One surah follows another with no waiting: the next one is made ready while the one before it is heard, in
/// the way the reader chose, the network or the phone.
class _Player extends AudioPlayerPlatform {
  _Player(super.id);
  final _c = StreamController<PlaybackEventMessage>.broadcast();
  static final List<String> loaded = [];
  static _Player? last;
  void end() => _c.add(PlaybackEventMessage(
      processingState: ProcessingStateMessage.completed, updateTime: DateTime.now(), updatePosition: const Duration(minutes: 1), bufferedPosition: Duration.zero, duration: const Duration(minutes: 1), icyMetadata: null, currentIndex: 0, androidAudioSessionId: null));
  void _say() => _c.add(PlaybackEventMessage(
      processingState: ProcessingStateMessage.ready, updateTime: DateTime.now(), updatePosition: Duration.zero, bufferedPosition: Duration.zero, duration: const Duration(minutes: 1), icyMetadata: null, currentIndex: 0, androidAudioSessionId: null));
  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _c.stream;
  @override
  Future<LoadResponse> load(LoadRequest r) async {
    final u = RegExp(r'(file|https?)://[^,}\s"]+').firstMatch(jsonEncode(r.audioSourceMessage.toMap()))?.group(0) ?? '';
    loaded.add(u);
    last = this;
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

/// Only this test's own server answers; nothing of the true network comes into it.
class _Near extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? c) => super.createHttpClient(c)
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (u, _, __) => u.host == '127.0.0.1' ? Socket.startConnect(u.host, u.port) : throw const SocketException('away');
}

void main() {
  test('one surah follows another with no waiting', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = _Near();
    SharedPreferences.setMockInitialValues({'hajuri78': true});
    final dir = Directory.systemTemp.createTempSync('aud');
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel == 'plugins.flutter.io/path_provider') return Future.value(const StandardMethodCodec().encodeSuccessEnvelope(dir.path));
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    JustAudioPlatform.instance = _Just();
    var slow = 0;
    final asked = <String>[];
    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    srv.listen((q) async {
      asked.add(q.uri.path);
      if (slow > 0) await Future<void>.delayed(Duration(milliseconds: slow));
      q.response.add(List.filled(5000, 7));
      await q.response.close();
    });
    await AppSettings.I.init();
    try {
      await UserStore.I.init();
    } catch (_) {}
    await QuranData.I.load();
    await Reciters.I.init();
    final a = AudioCtl.I;
    await a.init();
    final st = AppSettings.I;
    st.setNum('listenWayFixed', 1);
    final r = Reciter('tm:102', 'قارئ', RecKind.timed, 'http://127.0.0.1:${srv.port}/', sub: 'مرتل', readId: 102);
    Reciters.I.timed = [r];
    for (var s = 105; s <= 114; s++) {
      File('${dir.path}/timing_tm_102_$s.json').writeAsStringSync(jsonEncode([for (var k = 0; k <= QuranData.I.surahCount[s]; k++) {'ayah': k, 'start_time': k * 60000, 'end_time': k * 60000 + 59999}]));
    }
    void put(int s) => File(a.localSurah(r, s))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(4096, 1));
    Future<void> rest(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
    Reciters.I.select(r.id);

    // always from the network: the next one goes on from the network, and nothing is kept on the phone
    st.setNum('listenWay', 0);
    await a.playSurah(105);
    await rest(200);
    expect(_Player.loaded.last, startsWith('http:'));
    _Player.last!.end();
    await rest(300);
    expect(a.nowSurah, 106);
    expect(a.active, isTrue);
    expect(_Player.loaded.last, allOf(startsWith('http:'), contains('106')));
    expect(a.downloads, isEmpty);
    expect(asked, isEmpty, reason: 'nothing is brought');

    // always on the phone, and the next one had no time to come: it is heard at once all the same, and kept
    st.setNum('listenWay', 1);
    put(108);
    slow = 1500;
    await a.playSurah(108);
    await rest(200);
    expect(_Player.loaded.last, startsWith('file:'));
    _Player.last!.end();
    await rest(300);
    expect(a.nowSurah, 109);
    expect(a.active, isTrue);
    expect(a.waiting, isFalse);
    expect(_Player.loaded.last, allOf(startsWith('http:'), contains('109')), reason: 'heard without waiting for it');
    await rest(2000);
    expect(a.isSurahDownloaded(r, 109), isTrue);
    expect(a.nowSurah, 109, reason: 'its coming does not disturb the listening');

    // always on the phone, listened to for a while: the next two come ahead, one after the other
    slow = 0;
    put(111);
    await a.playSurah(111);
    await rest(3000);
    expect(a.isSurahDownloaded(r, 112), isFalse, reason: 'not before it is truly listened to');
    for (var i = 0; i < 40 && !a.isSurahDownloaded(r, 113); i++) {
      await rest(500);
    }
    expect(a.isSurahDownloaded(r, 112), isTrue);
    expect(a.isSurahDownloaded(r, 113), isTrue);
    expect(a.nowSurah, 111);
    expect(a.isSurahDownloaded(r, 114), isFalse, reason: 'no more than two ahead');
    _Player.last!.end();
    await rest(300);
    expect(a.nowSurah, 112);
    expect(_Player.loaded.last, allOf(startsWith('file:'), contains('112')));

    // the going on by itself turned off: nothing is brought, and it stops at the surah's end
    st.continueNext = false;
    put(105);
    await a.playSurah(105);
    await rest(13000);
    expect(a.isSurahDownloaded(r, 106), isFalse);
    _Player.last!.end();
    await rest(300);
    expect(a.active, isFalse);
    expect(a.error, isNull);
    await srv.close(force: true);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
