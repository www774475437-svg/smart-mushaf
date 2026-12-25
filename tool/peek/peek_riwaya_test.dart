import 'package:smart_mushaf/ui/reader.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/riwaya.dart';
import 'package:smart_mushaf/data/riwaya_hand.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';

/// Draws pages of the other readings in the mushaf's own place, as the app shows them, and checks
/// that every word of a reading is tied to an ayah of the app's counting.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('a reading in the mushaf page', (t) async {
    SharedPreferences.setMockInitialValues({});
    // the players and the like have no phone under them here: their calls are answered with nothing
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    final books = <String, RiwayaBook>{};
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
      for (final id in ['warsh', 'qaloon', 'shouba', 'bazzi']) {
        await _font('RW_$id', ['tool/riwaya/$id.ttf']);
        final b = parseRiwayaBook(<Object>[
          id,
          File('tool/riwaya/$id.json.gz').readAsBytesSync(),
          File('tool/riwaya/$id.g.gz').readAsBytesSync(),
        ]);
        expect(b, isNotNull, reason: id);
        books[id] = b!;
      }
    });
    expect(MushafLayout.I.ready, isTrue);
    final q = QuranData.I;

    // شعبة counts its ayahs as حفص does: the tie must give every ayah its own number
    final sh = books['shouba']!;
    var off = 0, all = 0;
    for (final pg in sh.pages) {
      for (final l in pg) {
        for (final w in l.words) {
          all++;
          final a = sh.ayahs[w.$1];
          if (q.ayahs[w.$4].s != a[0] || q.ayahs[w.$4].a != a[1]) off++;
        }
      }
    }
    expect(all, greaterThan(80000));
    expect(off, lessThan(5), reason: 'words of شعبة tied to another ayah');
    // in every reading a word stays in its surah, and the ayahs only go forward
    for (final b in books.values) {
      var last = -1, back = 0, astray = 0;
      for (final pg in b.pages) {
        for (final l in pg) {
          for (final w in l.words) {
            if (w.$4 < last) back++;
            last = w.$4;
            if (q.ayahs[w.$4].s != b.ayahs[w.$1][0]) astray++;
          }
        }
      }
      expect(back, 0, reason: b.id);
      expect(astray, 0, reason: b.id);
    }

    final col = pageColors(AppSettings.I.theme);
    Future<void> shot(String name, int page, {int? selected, Size size = const Size(393, 760)}) async {
      final key = GlobalKey();
      t.view.physicalSize = size * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Tajawal'),
        home: Material(
          color: col.bg,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: col.bg,
                child: SafeArea(child: PaperEdge(page: page, child: MushafLinesPage(key: ValueKey(name), page: page, selectedG: selected, onLongPress: (_) {}))),
              ),
            ),
          ),
        ),
      ));
      await t.runAsync(() async {
        for (final n in ['left', 'mid', 'crown', 'right']) {
          await precacheImage(AssetImage('assets/images/frame/$n.png'), key.currentContext!);
        }
        if (!MushafLayout.I.riwayaOn) await MushafLayout.I.ensureFont(page);
      });
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      await t.runAsync(() async {
        final r = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await r.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    AppSettings.I.showPageFrame = true;
    await shot('paper_3', 3);
    await shot('paper_300', 300);
    AppSettings.I.showPageFrame = false;
    await shot('mushaf_hafs_3', 3);
    // the two opening pages, upright and with the phone on its side: the lines must not reach into each other
    for (final p in [1, 2]) {
      await shot('mushaf_hafs_$p', p);
      await shot('side_hafs_$p', p, size: const Size(852, 393));
    }
    await shot('side_hafs_3', 3, size: const Size(852, 393));
    // the mushaf open on its side: two pages facing each other, the odd one on the right
    {
      final key = GlobalKey();
      t.view.physicalSize = const Size(852, 393) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Tajawal'),
        home: Material(
          color: col.bg,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: col.bg,
                child: Row(children: [
                  for (final p in [3, 4]) Expanded(child: MushafLinesPage(key: ValueKey('open$p'), page: p, onLongPress: (_) {})),
                ]),
              ),
            ),
          ),
        ),
      ));
      await t.runAsync(() async {
        for (final n in ['left', 'mid', 'crown', 'right']) {
          await precacheImage(AssetImage('assets/images/frame/$n.png'), key.currentContext!);
        }
        await MushafLayout.I.ensureFont(3);
        await MushafLayout.I.ensureFont(4);
      });
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      await t.runAsync(() async {
        final r = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await r.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/side_open_3_4.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }
    // the fonts' own pages are pictured here: with no network in the test, the page is written by the font
    RiwayaHand.debugWrite = true;
    for (final e in books.entries) {
      expect(MushafLayout.I.showBook(e.value), isTrue);
      expect(MushafLayout.I.riwayaOn, isTrue);
      for (final p in e.key == 'warsh' ? [1, 2, 3, 106, 604] : [3, 50]) {
        await shot('mushaf_${e.key}_$p', p);
      }
    }
    // the readings the Complex printed in handwriting: the printed page itself in the mushaf's place,
    // every line of words matched to its line on the page
    RiwayaHand.debugWrite = false;
    RiwayaHand.debugDir = 'tool/peek/hand';
    // the pages above were drawn by the font with nothing to read from: that failure is forgotten here
    RiwayaHand.I.debugForget();
    expect(MushafLayout.I.showBook(books['warsh']!), isTrue);
    for (final p in [1, 2, 4, 50, 604]) {
      final bk = await t.runAsync(() => RiwayaHand.I.book('warsh'));
      expect(bk, isNotNull, reason: 'handwritten index: ${RiwayaHand.lastError} in ${Directory.current.path}');
      final pc = await t.runAsync(() => RiwayaHand.I.pics('warsh', p));
      expect(pc, isNotNull, reason: 'handwritten pictures of page $p: ${RiwayaHand.lastError}');
      final ok = await t.runAsync(() => RiwayaHand.I.ensure('warsh', p));
      expect(ok, isTrue, reason: 'handwritten page $p');
      final cells = handCells(RiwayaHand.I.bookNow('warsh')!.pages[p - 1]!, MushafLayout.I.pages[p - 1]);
      expect(cells, isNotNull, reason: 'lines of page $p');
      final lines = MushafLayout.I.pages[p - 1];
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].kind == 'w') expect(cells![i].length, lines[i].words.length);
      }
      final gs = [for (final l in lines) for (final w in l.words) w.g];
      await shot('hand_warsh_$p', p, selected: p == 4 ? gs[gs.length ~/ 2] : null);
    }
    // شعبة: the basmala of الفاتحة is its first ayah, and the pieces of a line begin a hair apart
    expect(MushafLayout.I.showBook(books['shouba']!), isTrue);
    for (final p in [1, 2]) {
      final ok = await t.runAsync(() => RiwayaHand.I.ensure('shouba', p));
      expect(ok, isTrue, reason: 'handwritten شعبة page $p: ${RiwayaHand.lastError}');
      final lines = MushafLayout.I.pages[p - 1];
      final info = RiwayaHand.I.bookNow('shouba')!.pages[p - 1]!;
      expect(info.bands.length, lines.where((l) => l.kind == 'w').length, reason: 'lines of شعبة page $p');
      expect(handCells(info, lines), isNotNull, reason: 'places of شعبة page $p');
      await shot('hand_shouba_$p', p);
      await shot('side_hand_shouba_$p', p, size: const Size(852, 393));
    }
    RiwayaHand.debugDir = null;
    await t.runAsync(() => MushafLayout.I.setRiwaya('hafs'));
    expect(MushafLayout.I.riwayaOn, isFalse);
    await t.pumpWidget(const SizedBox());
  });
}
