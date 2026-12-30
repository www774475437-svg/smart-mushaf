// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
// A book's page turns under the finger wherever it lies, on the words too, on a Samsung as on an iPhone; a long press
// still selects, and a page made larger still goes up and down.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/book_marks.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/tafsir.dart';
import 'package:smart_mushaf/data/tafsir_book.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/book_pager.dart';
import 'package:smart_mushaf/ui/book_reader.dart';
import 'package:smart_mushaf/ui/common.dart' hide Icon;
import 'package:smart_mushaf/ui/library.dart';

void main() {
  testWidgets('a tafsir as a book', variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}), (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? clip;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel == 'flutter/platform' && message != null) {
        final c = const JSONMethodCodec().decodeMethodCall(message);
        if (c.method == 'Clipboard.setData') clip = (c.arguments as Map)['text'] as String?;
      }
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await BookMarks.I.load();
      await TafsirService.I.init();
      await TafsirBook.of(TafsirService.I.byId('saadi'));
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('Scheherazade', ['assets/fonts/Scheherazade-Regular.ttf']);
      await font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').take(2).join(' '));
    addTearDown(() => FlutterError.onError = old);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.4);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/tbook').createSync(recursive: true);
          File('peek/tbook/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    // a failed wish says so at once, with what the app itself complained of
    void expect(Object? a, Object? m, {String? reason}) {
      if (wrapMatcher(m).matches(a, {})) return;
      FlutterError.onError = old;
      fail('${reason ?? ''} got $a, wanted $m; ${errs.toSet().take(3).join(' | ')}');
    }

    final src = TafsirService.I.byId('saadi');
    Future<void> open({int? g, bool dark = false, Size size = const Size(393, 852)}) async {
      t.view.physicalSize = size * 2;
      t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      t.view.viewPadding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: buildTheme(dark),
            builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
            home: TafsirBookScreen(t: src, g: g)),
      ));
      for (var k = 0; k < 40 && find.byType(BookReaderScreen).evaluate().isEmpty; k++) {
        await go(100);
      }
      await go(600);
    }

    BookSource book() => t.widget<BookReaderScreen>(find.byType(BookReaderScreen)).book;
    await open(g: QuranData.I.gOf(3, 1));
    
    String at() => t.widgetList<Text>(find.textContaining('سورة آل عمران •')).map((x) => x.data).first!;
    final pc = t.widget<PageView>(find.byType(PageView)).controller!;
    for (final (n, f) in [('drag +', () => t.drag(find.byType(PageView), const Offset(300, 0))), ('fling +', () => t.fling(find.byType(PageView), const Offset(250, 0), 900)), ('timed +', () => t.timedDragFrom(const Offset(60, 400), const Offset(300, 0), const Duration(milliseconds: 250))), ('drag -', () => t.drag(find.byType(PageView), const Offset(-300, 0)))]) {
      final a = pc.page;
      await f();
      await go(900);
      expect(pc.page, n.endsWith('-') ? a! - 1 : a! + 1, reason: '$n on $defaultTargetPlatform ${at()}');
    }
    await t.longPressAt(const Offset(200, 320));
    await go(500);
    expect(find.text('مع العزو'), findsOneWidget, reason: 'a long press selects');
    await t.tapAt(const Offset(200, 860 - 20));
    await go(300);
    BookSize.size.value = BookSize.steps.last;
    await go(500);
    final lv = t.state<ScrollableState>(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await t.drag(find.byType(PageView), const Offset(0, -200));
    await go(500);
    expect(lv.position.pixels > 100, true, reason: 'the large page goes down');
    final z = pc.page;
    await t.timedDragFrom(const Offset(60, 400), const Offset(300, 0), const Duration(milliseconds: 250));
    await go(900);
    expect(pc.page, z! + 1, reason: 'the large page turns');
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.toSet().take(5).join(' | '));
  });
}
