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
import 'package:smart_mushaf/ui/reader.dart';

/// A reading whose handwritten pages are the printed book's own pictures (السوسي): its lines are not
/// always the lines the font writes, so every word is placed by its ayah. Every page of the reading
/// must give each of its words a place, and the pages are drawn to be looked at.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('a reading from the pictures of its printed pages', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    const id = 'soosi';
    RiwayaBook? book;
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
      await _font('RW_$id', ['tool/riwaya/$id.ttf']);
      book = parseRiwayaBook(<Object>[
        id,
        File('tool/riwaya/$id.json.gz').readAsBytesSync(),
        File('tool/riwaya/$id.g.gz').readAsBytesSync(),
      ]);
    });
    expect(book, isNotNull);
    expect(RiwayaHand.has(id), isTrue);
    AppSettings.I.showPageFrame = false;
    RiwayaHand.debugDir = Platform.environment['HAND_DIR'] ?? 'tool/peek/hand';
    RiwayaHand.I.debugForget();
    expect(MushafLayout.I.showBook(book!), isTrue);
    final bk = await t.runAsync(() => RiwayaHand.I.book(id));
    expect(bk, isNotNull, reason: 'index: ${RiwayaHand.lastError}');

    // every page: each word has a place inside the page, and the ayah's words lie where the ayah lies
    var words = 0, placed = 0, names = 0;
    for (var p = 1; p <= 604; p++) {
      final info = bk!.pages[p - 1];
      expect(info, isNotNull, reason: 'page $p');
      expect(info!.free, isTrue, reason: 'page $p');
      final lines = MushafLayout.I.pages[p - 1];
      final cells = handCells(info, lines);
      expect(cells, isNotNull, reason: 'places of page $p');
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].kind == 's' && cells![i].isNotEmpty) names++;
        if (lines[i].kind != 'w') continue;
        expect(cells![i].length, lines[i].words.length, reason: 'page $p line $i');
        for (final r in cells[i]) {
          words++;
          if (r.width > 0.5 && r.height > 5 && r.left >= info.vb.left - 1 && r.right <= info.vb.right + 1) placed++;
        }
      }
      names += info.heads.where((h) => !lines.any((l) => l.kind == 's' && l.surah == h.$1)).length;
    }
    expect(words, greaterThan(80000));
    expect(words - placed, lessThan(words ~/ 400), reason: 'words without a place: ${words - placed} of $words');
    expect(names, 114, reason: 'names of surahs with a plate');

    final col = pageColors(AppSettings.I.theme);
    Future<void> shot(String name, int page, {int? selected}) async {
      final key = GlobalKey();
      t.view.physicalSize = const Size(393, 760) * 3;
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

    final pagesToDraw = (Platform.environment['HAND_PAGES'] ?? '1,76,77').split(',').map(int.parse);
    for (final p in pagesToDraw) {
      final ok = await t.runAsync(() => RiwayaHand.I.ensure(id, p));
      expect(ok, isTrue, reason: 'pictures of page $p: ${RiwayaHand.lastError}');
      final lines = MushafLayout.I.pages[p - 1];
      final gs = [for (final l in lines) for (final w in l.words) w.g];
      await shot('scan_${id}_$p', p, selected: p == 76 || p == 50 ? gs[gs.length ~/ 2] : null);
    }
    RiwayaHand.debugDir = null;
    await t.runAsync(() => MushafLayout.I.setRiwaya('hafs'));
    await t.pumpWidget(const SizedBox());
  });
}
