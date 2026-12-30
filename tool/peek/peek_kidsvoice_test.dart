// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/kids.dart';
import 'package:smart_mushaf/services/kids_voice.dart';
import 'package:smart_mushaf/services/settings.dart';

/// The children's voices with no internet, with it, and when it goes and comes back; and the first road's record
/// carried to the new one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('what was done on the first road stays done', () async {
    // eleven letters and the first two sounds, kept by place, as the first version kept them
    SharedPreferences.setMockInitialValues({'kids_stars': jsonEncode({for (var i = 0; i < 30; i++) '$i': 1 + i % 3})});
    await AppSettings.I.init();
    await QuranData.I.load();
    final st = KidsStore.I;
    await st.load();
    expect(st.stars.length, 30);
    expect(st.stars['L0'], 1);
    expect(st.stars['L27'], 1);
    expect(st.stars['S0.1'], 3);
    // he stands after the furthest he reached, not back at the new first stages, and these are open to him
    expect(st.road[st.current].id, 'S0.2');
    expect(st.open(0), isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('kids_stars'), isNotNull, reason: 'the old record is not touched');
    // the same at every strength
    for (var l = 0; l < 3; l++) {
      st.setLevel(l);
      expect(st.road[st.current].id, 'S0.2');
      expect(st.done, 30);
    }
    st.setLevel(1);
  });

  test('voices: inside the app, ahead, all at once, and without the internet', () async {
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final spoken = <String>[];
    bm.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (c) async {
      if (c.method == 'speak') spoken.add('${c.arguments is Map ? c.arguments['text'] : c.arguments}');
      return 1;
    });
    final dir = Directory.systemTemp.createTempSync('kv');
    KidsVoice.debugDir = dir;
    var net = false;
    final asked = <String>[];
    // the parcels as they stand on the server
    Uint8List parcel(int k) {
      final names = kidClips().keys.where((c) => kidPackOf(c) == k).toList();
      final t = utf8.encode(jsonEncode({for (final (i, n) in names.indexed) n: [i * 4, 4]}));
      final b = BytesBuilder()..add((ByteData(4)..setUint32(0, t.length)).buffer.asUint8List())..add(t);
      for (var i = 0; i < names.length; i++) {
        b.add([1, 2, 3, i & 255]);
      }
      // as long as the app's table says it is, or it would be taken for one cut on its way
      final size = (jsonDecode(File('assets/kids/voice/index.json').readAsStringSync())['size'] as Map)['p$k'] as int;
      b.add(Uint8List(size - b.length));
      return b.toBytes();
    }

    KidsVoice.debugGet = (u) async {
      asked.add(u.toString());
      if (!net) return null;
      final m = RegExp(r'p(\d)\.bin$').firstMatch(u.path);
      return m != null ? parcel(int.parse(m.group(1)!)) : Uint8List(2000);
    };
    final v = KidsVoice.I;
    await v.load();
    expect(v.hasPack(0), isTrue, reason: 'the first parcel is inside the app');
    final st = KidsStore.I;
    final road = st.road;
    // and every word of its lessons is in it, a recording that can be heard
    for (final c in kidClips().keys.where((c) => kidPackOf(c) == 0)) {
      expect(File('${dir.path}/$c.mp3').lengthSync(), greaterThan(2500), reason: c);
    }
    // the first stages need nothing from outside
    for (final s in road.takeWhile((s) => s.kind != KidKind.habit)) {
      expect(kidPackFor(s), 0, reason: s.id);
    }
    // near the sounds, with no internet: it asks, gets nothing, and the phone's voice says it with a word shown
    final at = road.indexWhere((s) => s.kind == KidKind.sound);
    v.enter(at);
    await v.near(at);
    expect(v.hasPack(1), isFalse);
    expect(asked, isNotEmpty);
    await v.say(['s0_01_0']);
    expect(spoken, contains(KidItem('s:0:1:0').show));
    expect(v.needNet, isTrue);
    // an ayah is never read by the phone's voice
    spoken.clear();
    expect(await v.ayah(0), isFalse);
    expect(spoken, isEmpty);
    // the internet is back: it comes by itself, and the word goes
    net = true;
    await v.near(at);
    expect(v.hasPack(1), isTrue);
    expect(v.needNet, isFalse);
    // the ayat of the next stages came too
    final ay = road.skip(at).take(KidsVoice.ahead).where((s) => s.kind == KidKind.ayah);
    for (final s in ay) {
      expect(dir.listSync().any((f) => f.path.endsWith('a_${st.reciter}_${QuranData.I.ayahs[s.g].s.toString().padLeft(3, '0')}${QuranData.I.ayahs[s.g].a.toString().padLeft(3, '0')}.mp3')), isTrue);
    }
    // what is here is not asked for again
    asked.clear();
    await v.near(at);
    expect(asked, isEmpty);
    // all of it
    expect(v.allVoice, isFalse);
    expect(await v.bringAll(), isTrue);
    expect(v.allVoice, isTrue);
    for (final c in kidClips().keys) {
      if (kidPackOf(c) == 0 && !File('assets/kids/voice/p0.bin').existsSync()) continue;
      expect(kidPackOf(c) == 0 || File('${dir.path}/$c.mp3').existsSync(), isTrue, reason: c);
    }
    v.leave();
    dir.deleteSync(recursive: true);
  });
}
