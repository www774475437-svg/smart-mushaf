// «استخدام التخزين»: every file is counted once and under its own name, only what may leave leaves, and the page is
// drawn as it stands (day, night, small phone, English), then a part is chosen and removed.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/main.dart';
import 'package:smart_mushaf/services/audio.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/storage_map.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';
import 'package:smart_mushaf/ui/storage_screen.dart';

late Directory box;
String sid(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');

void put(String path, int kb, {int daysAgo = 0}) {
  final f = File('${box.path}/$path')..createSync(recursive: true);
  f.openSync(mode: FileMode.write)
    ..truncateSync(kb * 1000)
    ..closeSync();
  f.setLastModifiedSync(DateTime.now().subtract(Duration(days: daysAgo, minutes: 10)));
}

bool has(String path) => File('${box.path}/$path').existsSync();

void fill() {
  box = Directory.systemTemp.createTempSync('stor');
  final r = Reciters.I;
  put('Documents/audio/${sid(r.maher.id)}/002.mp3', 118000);
  put('Documents/audio/${sid(r.maher.id)}/003.mp3', 74000);
  put('Documents/audio/${sid(r.hajuri.id)}/018.mp3', 90000);
  put('Documents/audio/${sid(r.hajuri.id)}/019.mp3.part', 9000);
  put('Documents/kutub/bukhari.json.gz', 6200);
  put('Documents/pdf/bukhari_0.pdf', 31000);
  put('Documents/lib_ibnkathir_en.json.gz', 4100);
  put('Documents/tafsir_tabari.json.gz', 11000);
  put('Documents/tafsir_tabari_part.json', 300);
  put('Documents/riwaya_v1/warsh.ttf', 2100);
  put('Documents/riwaya_v1/warsh.json.gz', 900);
  put('Documents/riwaya_hand_v1/qaloon/t/004.webp', 14000);
  put('Documents/tajweed/p50.ttf.gz', 38000);
  put('Documents/watchbg/n_12.jpg', 8000);
  put('Documents/watchbg/m_77.jpg', 2500);
  put('Documents/watchbg/c_1.jpg', 400);
  put('Documents/mj_1.m4a', 700);
  put('Documents/timing_x_2.json', 20);
  put('Library/Application Support/asr_max/model.int8.onnx', 19000);
  put('Library/Application Support/asr_fc/model.int8.onnx', 174000);
  put('Library/Application Support/kids_voice_v1/a.mp3', 62000);
  put('Library/Application Support/kalima2/7.jpg', 17000);
  put('Library/Application Support/firestore/main.sqlite', 5000);
  put('Library/Caches/surah_out/x.mp3', 45000, daysAgo: 3);
  put('Library/Caches/app/Cache.db', 1200, daysAgo: 9);
  put('Library/Caches/WebKit/a', 1100, daysAgo: 9);
  put('tmp/movie.mp4', 88000);
  put('app/App.framework/App', 277600);
  StorageMap.debugRoots = {
    'home': box.path,
    'docs': '${box.path}/Documents',
    'support': '${box.path}/Library/Application Support',
    'cache': '${box.path}/Library/Caches',
    'tmp': '${box.path}/tmp',
  };
}

Future<void> _font(String f, List<String> l) async {
  final x = FontLoader(f);
  for (final p in l) {
    x.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await x.load();
}

Future<void> _ready() async {
  SharedPreferences.setMockInitialValues({'seenWelcome': true, 'lang': 'ar', 'x_permAsked': 1, 'riwaya': 'warsh'});
  final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  bm.allMessagesHandler = (channel, handler, message) {
    if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
    if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
    return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
  };
  await AppSettings.I.init();
}

void main() {
  test('where every file belongs', () {
    expect(keyOfFile('docs', 'audio/afs/002.mp3'), 'audio:afs');
    expect(keyOfFile('docs', 'audio/afs/002.mp3.part'), 'temp');
    expect(keyOfFile('docs', 'tafsir_tabari_full.json'), 'tafsir:tabari');
    expect(keyOfFile('docs', 'lib_en_sahih.json.gz'), 'tafsir:en_sahih');
    expect(keyOfFile('docs', 'pdf/sahih_muslim_3.pdf'), 'pdf:sahih_muslim');
    expect(keyOfFile('docs', 'watchbg/m_9.jpg'), 'mine');
    expect(keyOfFile('docs', 'something/new.bin'), 'other');
    expect(keyOfFile('support', 'asr_max/tokens.txt'), 'app:asr');
    expect(keyOfFile('support', 'asr_ctc/tokens.txt'), 'model:ctc');
    expect(keyOfFile('support', 'asr/tokens.txt'), 'model:base');
    expect(keyOfFile('support', 'firestore/x'), 'other');
    expect(keyOfFile('cache', 'fm_cache/sizeMonitor.bin'), 'other');
    expect(keyOfFile('cache', 'x/Cache.db-wal'), 'other');
    expect(keyOfFile('tmp', 'a.mp4'), 'temp');
  });

  testWidgets('what came by itself leaves once heard; what he asked for stays', (t) async {
    await t.runAsync(() async {
      await _ready();
      StorageMap.debugOn = true;
      final now = DateTime.now().millisecondsSinceEpoch;
      final p = await SharedPreferences.getInstance();
      final id = Reciters.I.maher.id;
      await p.setStringList('autoBrought', ['$id|2|${now - 2 * 86400000}', '$id|3|$now']);
      await AudioCtl.I.dropHeard(opening: true);
      expect(p.getStringList('autoBrought'), ['$id|3|$now']);
      await AudioCtl.I.dropHeard();
      expect(p.getStringList('autoBrought'), ['$id|3|$now'], reason: 'nothing plays: what came today waits');
      StorageMap.debugOn = false;
    });
  });

  testWidgets('what is asked for leaves, and nothing else', (t) async {
    await t.runAsync(() async {
      await _ready();
      fill();
      final s = StorageMap.I;
      await s.look();
      final files = box.listSync(recursive: true).whereType<File>().fold(0, (a, f) => a + f.lengthSync());
      expect(s.total, files, reason: 'every file once');
      // the reading he reads in, the app, the instant model and his own things are locked
      expect({for (final e in s.items) if (e.locked) e.key}, {'riwaya:warsh', 'app:asr', 'mine', 'other'});
      await s.remove({for (final e in s.items) e.key});
      for (final p in ['Documents/riwaya_v1/warsh.ttf', 'Documents/watchbg/m_77.jpg', 'Documents/watchbg/c_1.jpg', 'Documents/mj_1.m4a', 'Documents/timing_x_2.json',
          'Library/Application Support/asr_max/model.int8.onnx', 'Library/Application Support/firestore/main.sqlite', 'Library/Caches/app/Cache.db', 'Library/Caches/WebKit/a', 'app/App.framework/App']) {
        expect(has(p), true, reason: '$p stays');
      }
      for (final p in ['Documents/audio/${sid(Reciters.I.maher.id)}/002.mp3', 'Documents/tafsir_tabari.json.gz', 'Documents/tafsir_tabari_part.json', 'Documents/riwaya_hand_v1/qaloon/t/004.webp',
          'Library/Application Support/asr_fc/model.int8.onnx', 'Library/Application Support/kids_voice_v1/a.mp3', 'tmp/movie.mp4', 'Library/Caches/surah_out/x.mp3']) {
        expect(has(p), false, reason: '$p leaves');
      }
      expect(s.items.every((e) => e.locked), true);
      box.deleteSync(recursive: true);
    });
  });

  testWidgets('its place in the settings', (t) async {
    StorageMap.debugOn = true;
    await t.runAsync(() async {
      await _ready();
      fill();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('packages/cupertino_icons/CupertinoIcons', [Directory('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev').listSync().firstWhere((d) => d.path.contains('cupertino_icons')).path + '/assets/CupertinoIcons.ttf']);
      await StorageMap.I.look();
    });
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      t.view.viewPadding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!), home: const SettingsScreen())));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      Directory('peek').createSync();
      File('peek/storage_set.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
    StorageMap.debugOn = false;
    box.deleteSync(recursive: true);
  });

  for (final (name, size, theme, lang) in const [
    ('day', Size(393, 852), ReadTheme.day, 'ar'),
    ('night', Size(393, 852), ReadTheme.night, 'ar'),
    ('small', Size(320, 568), ReadTheme.day, 'ar'),
    ('en', Size(393, 852), ReadTheme.day, 'en'),
  ]) {
    testWidgets('page $name', (t) async {
      StorageMap.debugOn = true;
      await t.runAsync(() async {
        await _ready();
        AppSettings.I.lang = lang;
        fill();
        await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
        await _font('packages/cupertino_icons/CupertinoIcons', [Directory('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev').listSync().firstWhere((d) => d.path.contains('cupertino_icons')).path + '/assets/CupertinoIcons.ttf']);
        await StorageMap.I.look();
      });
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      t.view.viewPadding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      addTearDown(t.view.reset);
      AppSettings.I.theme = theme;
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(theme == ReadTheme.night),
          builder: (c, w) => Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
          home: const StorageScreen(),
        ),
      ));
      Future<void> settle() async {
        for (var i = 0; i < 14; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> shot(String n) => t.runAsync(() async {
            final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
            Directory('peek').createSync();
            File('peek/storage_${name}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });
      await settle();
      await shot('1');
      if (name == 'day') {
        await t.tapAt(const Offset(267, 220));
        await settle();
        await shot('2');
        await t.tap(find.textContaining('التلاوات').first);
        await settle();
        await t.tap(find.text(Reciters.I.maher.name));
        await settle();
        await shot('3');
      }
      await t.drag(find.byType(ListView), const Offset(0, -900));
      await settle();
      await shot('4');
      if (name == 'day') {
        await t.drag(find.byType(ListView), const Offset(0, 300));
        await settle();
        await t.tap(find.textContaining('احذف المحدد'));
        await settle();
        await shot('5');
        await t.tap(find.text('احذف'));
        await settle();
        await settle();
        expect(has('Documents/audio/${sid(Reciters.I.maher.id)}/002.mp3'), false);
        expect(has('Documents/audio/${sid(Reciters.I.hajuri.id)}/018.mp3'), true);
        expect(has('tmp/movie.mp4'), false);
        await shot('6');
        // what is there to be had and was never downloaded: the other readings, and the ways to the rest
        await t.drag(find.byType(ListView), const Offset(0, -700));
        await settle();
        await shot('7');
        expect(find.text('متاح ولم تنزّله'), findsOneWidget);
        expect(find.textContaining('ورش عن نافع'), findsOneWidget);
        expect(find.text('نزّل'), findsWidgets);
        expect(find.text('تلاوات القرّاء'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
      StorageMap.debugOn = false;
      box.deleteSync(recursive: true);
    });
  }
}
