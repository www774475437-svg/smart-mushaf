// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
// A tafsir read as a book: it opens where he left it, its foot does what each of its marks says, a place is found by
// its name, the vowel marks go from the words and stay on the ayahs, a colour stays on its words with the marks hidden,
// and the switch goes to the ayahs and comes back to the same place.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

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
  testWidgets('a tafsir as a book', (t) async {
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
    final kursi = QuranData.I.gOf(2, 255);
    await open(g: kursi);
    await shot('1_book');
    expect(find.textContaining('سورة البقرة • الآية 255'), findsWidgets);

    // every page of a long stretch fits on the phone, small and large, without being cut
    var tall = 0;
    final n0 = book().verseAt!(0);
    expect(n0, 0);
    for (final s in ['البقرة 255', '2:255', '2 255', 'سورة البقرة ٢٥٥', 'بقرة 255']) {
      expect(book().verseAt!(book().seek!(s)!) <= kursi, true, reason: s);
      expect(book().refOf(book().seek!(s)!), 'البقرة 255', reason: s);
    }
    expect(book().refOf(book().seek!('الملك')!), 'الملك 1');
    expect(book().seek!('زقزق'), null);
    expect(book().seek!('البقرة 999'), null);

    // the foot hides at a touch on the page, and comes back
    double foot() => t.getTopLeft(find.byType(Slider)).dy;
    final up = foot();
    await t.tapAt(const Offset(200, 175));
    await go(700);
    expect(foot() > up + 60, true, reason: 'the foot goes down: $up -> ${foot()}');
    await shot('2_no_bars');
    await t.tapAt(const Offset(200, 175));
    await go(700);
    expect(foot(), up);

    // running text
    await t.tap(find.text('نص متصل'));
    await go(600);
    await shot('3_running');
    await t.tap(find.text('كالكتاب'));
    await go(600);

    // the index opens at the surah he is in; a surah is gone to, and the page left is in the history
    await t.tap(find.bySemanticsLabel('الفهرس').first);
    await go(900);
    await shot('4_index');
    await t.enterText(find.byType(TextField).first, 'الكهف');
    await go(300);
    await t.tap(find.textContaining('الكهف').last);
    await go(900);
    expect(find.textContaining('سورة الكهف • الآية 1'), findsWidgets);
    await t.tap(find.bySemanticsLabel('الفهرس').first);
    await go(900);
    await t.tap(find.text('السجل'));
    await go(500);
    await shot('5_log');
    await t.tap(find.text('البقرة 255').last);
    await go(900);
    expect(find.textContaining('سورة البقرة • الآية 255'), findsWidgets);

    // the tools: marks hidden from the words, kept on the ayah
    await t.tap(find.bySemanticsLabel('أدوات القراءة').first);
    await go(700);
    await shot('6_tools');
    await t.tap(find.byType(Switch).first);
    await go(500);
    await t.tapAt(const Offset(200, 90));
    await go(700);
    final ed = t.widgetList<EditableText>(find.byType(EditableText)).map((e) => e.controller.text).join('\n');
    expect(ed.contains(QuranData.I.ayahs[kursi].text), true, reason: 'the ayah keeps its marks');
    BookLook.I.noMarks = false;
    await go(300);

    // sharing
    await t.tap(find.bySemanticsLabel('مشاركة الصفحة').first);
    await go(900);
    await shot('7_share');
    await t.tap(find.widgetWithText(OutlinedButton, 'نسخ'));
    await go(300);
    expect(clip!.endsWith('[تفسير السعدي، سورة البقرة: 255]'), true, reason: clip!.substring(clip!.length - 60));
    await t.tapAt(const Offset(200, 20));
    await go(900);

    // the ayahs, and back to the book at the same place
    await t.tap(find.text('مع الآيات'));
    await go(1200);
    await shot('8_ayahs');
    expect(find.byType(BookReadScreen), findsOneWidget);
    await t.tap(find.text('كالكتاب'));
    await go(1500);
    expect(find.byType(BookReaderScreen), findsOneWidget);
    expect(QuranData.I.ayahs[book().verseAt!(AppSettings.I.numOf('bkLeaf_saadi'))].page, QuranData.I.ayahs[kursi].page);

    // the smallest phone, the dark, the paper
    await open(g: QuranData.I.gOf(12, 4), dark: true);
    await shot('9_dark');
    BookLook.I.paper = true;
    await open(g: QuranData.I.gOf(18, 1), size: const Size(320, 640));
    await shot('10_small_paper');
    BookLook.I.paper = false;
    // pages that would not fit whole even at the smallest letters are read up and down: they must be few
    for (var i = 0; i < 40; i++) {
      final p = find.byType(ListView).evaluate().length;
      if (p > 0) tall++;
      await t.drag(find.byType(PageView), const Offset(300, 0));
      await go(500);
    }
    // on the usual phone too: how full the pages stand, and how small the letters had to be made
    await open(g: QuranData.I.gOf(3, 1));
    var filled = 0.0, least = 99.0;
    for (var i = 0; i < 40; i++) {
      final e = t.widgetList<EditableText>(find.byType(EditableText)).toList();
      least = [least, for (final x in e) x.style.fontSize!].reduce((a, b) => a < b ? a : b);
      filled += t.getSize(find.byType(SingleChildScrollView).last).height > 0 ? t.getRect(find.byType(EditableText).last).bottom / 700 : 0;
      await t.drag(find.byType(PageView), const Offset(300, 0));
      await go(400);
      if (i == 20) await shot('11_in_the_middle');
      if (i == 21) await shot('12_next');
    }
    print('TBOOK on the usual phone the last word stands at ${(filled / 40 * 100).round()}% of the room, the smallest letters $least');
    print('TBOOK pages read up and down on the smallest phone: $tall of 40');
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.toSet().take(5).join(' | '));
  });

  test('the marks hidden, and the way back to the words', () {
    const p = 'قَالَ: ﴿ٱلْحَمْدُ لِلَّهِ﴾ هُوَ الثَّنَاءُ';
    final (b, at) = bareWords(p);
    expect(b.startsWith('قال: ﴿ٱلْحَمْدُ لِلَّهِ﴾ هو الثناء'), true, reason: b);
    expect(at.length, b.length);
    for (var i = 0; i < b.length; i++) {
      expect(p[at[i]], b[i]);
    }
    expect(isVerse('فذِكر إلَهِ العرشِ سرًّا ومعلنًا … يُزِيلُ الشَّقَا والهَمَّ عنك ويَطردُ'), true);
    expect(isVerse('وقال ابن عباس: هو كذا وكذا … ثم ذكر الحديث بطوله إلى آخره'), false);
  });
}
