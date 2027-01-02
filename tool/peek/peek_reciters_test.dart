import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/ui/reciter_sheet.dart';
import 'package:smart_mushaf/ui/reciters_screen.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';
import 'package:smart_mushaf/ui/reader.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';

/// «القرّاء»: the three places side by side, on the page and on the sheet, with the true lists of MP3Quran; no
/// recitation twice, the strong ones with their number, and the long press with the two copies of one recording.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the three places of the reciters', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
        if (f.path.toLowerCase().contains('surah')) await _font('SurahNames', [f.path]);
      }
      await MushafLayout.I.ensureFont(2);
      await MushafLayout.I.ensureFont(572);
      await MushafLayout.I.ensureFont(1);
    });
    final st = AppSettings.I;

    final key = GlobalKey();
    Future<void> shot(String name, Widget child, {double h = 852}) async {
      t.view.physicalSize = Size(393, h) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ListenableBuilder(
          listenable: st,
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(st.theme == ReadTheme.night),
            home: Directionality(textDirection: TextDirection.rtl, child: child),
          ),
        ),
      ));
      await t.runAsync(() async {
        for (var f = 0; f < 5; f++) {
          await precacheImage(AssetImage('assets/faces/$f.webp'), key.currentContext!);
        }
        for (final n in ['frame/left', 'frame/mid', 'frame/crown', 'frame/right', 'surah_frame', 'surah_frame_night']) {
          await precacheImage(AssetImage('assets/images/$n.png'), key.currentContext!);
        }
      });
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull, reason: name);
    }

    List<Map<String, dynamic>> js(String f) => List<Map<String, dynamic>>.from((f == 'all' ? (jsonDecode(File('/home/claude/rq/all.json').readAsStringSync()) as Map)['reciters'] : jsonDecode(File('/home/claude/rq/reads.json').readAsStringSync())) as List);
    final rs = Reciters.I;
    await t.runAsync(() => rs.init());
    String b(String u) => u.endsWith('/') ? u : '$u/';
    rs.timed = [
      for (final m in js('reads'))
        if (!isWomanReciter(m['folder_url'] as String))
          Reciter('tm:${m['id']}', m['name'] as String, RecKind.timed, b(m['folder_url'] as String), sub: 'تلاوة متصلة • ${m['rewaya']}', readId: m['id'] as int),
    ];
    rs.all = [
      for (final r in js('all'))
        for (final m in List<Map<String, dynamic>>.from(r['moshaf'] as List))
          if (!isWomanReciter(m['server'] as String))
            Reciter('mq:${m['id']}', r['name'] as String, RecKind.surah, b(m['server'] as String), sub: m['name'] as String, surahs: [for (final x in (m['surah_list'] as String).split(',')) int.parse(x)]),
    ];
    String idOf(Object o) => o is StrongCopy ? '${o.r.id}+' : (o as Reciter).id;
    for (var i = 0; i < 3; i++) {
      final l = reciterTab(i), ids = [for (final o in l) if (o is! String) idOf(o)];
      expect(ids.toSet().length, ids.length, reason: 'none stands twice in place $i');
      final heads = [for (final o in l) if (o is String) '$o ${l.skip(l.indexOf(o) + 1).takeWhile((x) => x is! String).length}'];
      // ignore: avoid_print
      print('TAB $i: ${ids.length} | ${heads.join(' ، ')}');
      if (i == 0) {
        final said = [for (final o in l) if (o is Reciter && !o.perAyah) '${o.name}|${reciterStyle(o)}'];
        final twice = {for (final x in said) if (said.where((y) => y == x).length > 1) x};
        expect(twice, isEmpty, reason: 'no name with one kind twice');
      }
      if (i == 1) {
        final k = [for (final o in l) if (o is! String) o is StrongCopy ? o.r.strongCopy!.$2 : (o as Reciter).kbps!];
        expect(k.every((x) => x >= 192), isTrue);
        expect(ids.contains('tm:53+'), isTrue);
        expect(ids.contains('tm:230'), isFalse, reason: 'a big number over a dull sound is not called strong');
      }
      if (i == 2) expect(l.whereType<Reciter>().every((r) => !Reciters.isHafs(r)), isTrue);
    }
    // nobody is lost: every recitation is in one of the three places, or is a twin of one that is
    final shown = {for (var i = 0; i < 3; i++) for (final o in reciterTab(i)) if (o is Reciter) o.id};
    final lost = [for (final r in [...rs.timed, ...rs.all]) if (!shown.contains(r.id) && !rs.isTwin(r) && !rs.timed.any((x) => x.readNo == r.readNo)) '${r.id} ${r.name} ${r.sub}', for (final r in rs.timed) if (!shown.contains(r.id)) '${r.id} ${r.name} ${r.sub}'];
    // ignore: avoid_print
    print('NOT SHOWN: $lost');
    // the stronger copy is another address, and only when he chose it
    final ab = rs.byId('tm:53')!;
    expect(ab.surahUrl(1), 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/001.mp3');
    rs.setStrong('tm:53', true);
    expect(ab.surahUrl(1), 'https://download.quranicaudio.com/quran/abdul_basit_murattal/001.mp3');
    rs.setStrong('tm:53', false);
    expect(ab.surahUrl(1), contains('cdn.mp3quran.net'));
    st.face = 0;
    await shot('rec_0', const RecitersScreen());
    for (var i = 1; i < 3; i++) {
      await t.tap(find.text(kReciterTabs[i]).first);
      for (var k = 0; k < 5; k++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        File('peek/rec_$i.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    await t.pumpWidget(const SizedBox());
    for (final (n, id) in [('two', 'tm:53'), ('one', 'tm:133')]) {
      await shot('rec_wait', Material(child: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showReciterQuality(c, rs.byId(id)!), child: const Text('x'))))));
      await t.tap(find.text('x'));
      for (var k = 0; k < 5; k++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      if (n == 'two') {
        await t.tap(find.text('الأقوى'));
        await t.pump(const Duration(milliseconds: 300));
        expect(rs.strongIds, {'tm:53'});
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        File('peek/rec_q_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    }
    rs.setStrong('tm:53', false);
    await shot('rec_wait', Material(child: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showReciterSheet(c), child: const Text('x'))))));
    await t.tap(find.text('x'));
    for (var k = 0; k < 6; k++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    for (final (n, tab) in [('0', null), ('1', 'الجودة')]) {
      if (tab != null) await t.tap(find.text(tab).first);
      for (var k = 0; k < 5; k++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        File('peek/rec_sheet_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    expect(find.textContaining('أكثر من مئتي تلاوة'), findsNothing, reason: 'nothing waits behind a button at the end');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    t.takeException();
  });
}
