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
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_ayah.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';
import 'package:smart_mushaf/ui/reader.dart';

/// A page (or an ayah) whose own letters are still being opened is never written in other letters:
/// it waits, and then comes as it is printed. Where its letters cannot be had, it is written plainly.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void _none(int g) {}

int _texts(WidgetTester t, bool Function(String f) fam) {
  var n = 0;
  for (final e in t.allWidgets) {
    if (e is! RichText) continue;
    // every piece of writing on the screen ends as a RichText: its own style and those inside it
    e.text.visitChildren((sp) {
      final f = sp.style?.fontFamily;
      if (f != null && fam(f) && sp is TextSpan && (sp.text ?? '').trim().isNotEmpty) n++;
      return true;
    });
  }
  return n;
}

bool _hidden(WidgetTester t) => t.allWidgets.any((w) => w is Opacity && w.opacity == 0);

void main() {
  testWidgets('never the plain letters first', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.startsWith('dev.flutter.pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await AppFonts.init();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
    });
    final lay = MushafLayout.I;
    debugPrint('WAIT qcf=${lay.qcf} glyphsShown=${lay.glyphsShown} edition=${lay.edition}');
    expect(lay.glyphsShown, true);
    final key = GlobalKey();
    Future<void> open(Widget page) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          home: Directionality(textDirection: TextDirection.rtl, child: page),
        ),
      ));
      await t.pump(const Duration(milliseconds: 30));
    }

    Future<void> save(String name) async {
      final e = t.takeException();
      if (e != null) debugPrint('PEEK $name: ${e.toString().split('\n').take(6).join(' | ')}');
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    bool plain(String f) => f == 'UthmanicHafs';

    // 1. a page of the mushaf, its font not opened yet
    expect(lay.fontReady(300), false);
    await open(const Scaffold(body: SafeArea(child: MushafLinesPage(page: 300, onLongPress: _none))));
    final p0 = _texts(t, plain), g0 = _texts(t, (f) => f == 'QCF300');
    await save('wait_page_before');
    await t.runAsync(() async {
      for (var i = 0; i < 40 && !lay.fontReady(300); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    final p1 = _texts(t, plain), g1 = _texts(t, (f) => f == 'QCF300');
    await save('wait_page_after');
    debugPrint('WAIT page: before plain=$p0 own=$g0 | after plain=$p1 own=$g1 ready=${lay.fontReady(300)}');
    expect(p0, 0);
    expect(g0, 0);
    expect(p1, 0);
    expect(g1 > 50, true);

    // 2. the long scroll: the waiting page has a height, and nothing breaks
    await open(Scaffold(body: ListView(children: const [MushafPage(page: 310, expand: false, onLongPress: _none)])));
    debugPrint('WAIT scroll: plain=${_texts(t, plain)} err=${t.takeException()}');
    expect(_texts(t, plain), 0);

    // 3. one ayah on a card
    final g = QuranData.I.pageAyahs[420].first;
    await open(Scaffold(body: Center(child: MushafAyah(g, size: 24, ink: Colors.black, dark: false))));
    final h0 = _hidden(t);
    debugPrint('WAIT ayah: opened hidden=$h0 ready=${lay.fontReady(420)}');
    await t.runAsync(() async {
      for (var i = 0; i < 40 && !lay.fontReady(420); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    final h1 = _hidden(t), a1 = _texts(t, (f) => f == 'QCF420');
    debugPrint('WAIT ayah: hidden before=$h0 after=$h1 own after=$a1');
    expect(h0, true);
    expect(h1, false);
    expect(a1 > 0, true);

    // 4. the reader: a far move keeps the page he was on until the far page is ready
    await t.runAsync(() async {
      for (final p in [10, 11, 12, 9, 8]) {
        await lay.ensureFont(p);
      }
    });
    rootTab.value = kTabMushaf;
    await open(const MushafScreen(page: 10, embedded: true));
    await t.pump(const Duration(milliseconds: 300));
    expect(lay.fontReady(500), false);
    mushafRequest.value = (500, null);
    await t.pump(const Duration(milliseconds: 16));
    final far0 = find.byWidgetPredicate((w) => w is MushafPage && w.page == 500).evaluate().length;
    final near0 = find.byWidgetPredicate((w) => w is MushafPage && w.page == 10).evaluate().length;
    final plainMid = _texts(t, plain);
    await t.runAsync(() async {
      for (var i = 0; i < 40 && !lay.fontReady(500); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final far1 = find.byWidgetPredicate((w) => w is MushafPage && w.page == 500).evaluate().length;
    final own1 = _texts(t, (f) => f == 'QCF500');
    final fams = <String, int>{};
    for (final e in t.allWidgets) {
      if (e is! RichText) continue;
      e.text.visitChildren((sp) {
        final f = sp.style?.fontFamily;
        if (f != null) fams[f] = (fams[f] ?? 0) + 1;
        return true;
      });
    }
    for (final pg in [10, 500]) {
      final f = find.byWidgetPredicate((w) => w is MushafPage && w.page == pg);
      if (f.evaluate().isEmpty) continue;
      final rich = find.descendant(of: f, matching: find.byType(RichText)).evaluate().length;
      final lines = find.descendant(of: f, matching: find.byType(MushafLinesPage)).evaluate().length;
      final paints = find.descendant(of: f, matching: find.byType(CustomPaint)).evaluate().length;
      final spin = find.descendant(of: f, matching: find.byType(CircularProgressIndicator)).evaluate().length;
      debugPrint('WAIT reader page $pg: rich=$rich lines=$lines paints=$paints spin=$spin');
    }
    debugPrint('WAIT reader fams: $fams ready500=${lay.fontReady(500)}');
    await save('wait_reader_after');
    debugPrint('WAIT reader: mid far=$far0 near=$near0 plain=$plainMid | after far=$far1 own=$own1 plain=${_texts(t, plain)} err=${t.takeException()}');
    expect(far0, 0);
    expect(near0, 1);
    expect(plainMid, 0);
    expect(far1, 1);
    expect(own1 > 50, true);

    // 5. its letters cannot be had (the first print, no net): the page is written plainly, not left empty
    lay.edition = 1;
    await open(const Scaffold(body: SafeArea(child: MushafLinesPage(page: 200, onLongPress: _none))));
    final e0 = _texts(t, plain);
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 3));
    });
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    final e1 = _texts(t, plain);
    await save('wait_gone');
    debugPrint('WAIT gone: plain before=$e0 after=$e1 ready=${lay.fontReady(200)} err=${t.takeException()}');
    lay.edition = 2;
    // the reader's own timers end with it
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
    expect(e1 > 50, true);
  });
}
