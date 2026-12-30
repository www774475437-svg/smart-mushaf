// ignore_for_file: invalid_use_of_visible_for_testing_member
// A book's page: a selection passes from one paragraph into the next, the page is as tall as it was when each
// paragraph was a text of its own, and the board over the selected words does what each of its buttons says.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/book_marks.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/book_pager.dart';
import 'package:smart_mushaf/ui/common.dart';

const _paras = [
  ('فصل في فضل الذكر', true),
  ('على ذِكر اللَّه ودعائه وكثرةِ اللجأ إليه فإنَّ قلبَه يكون مطمئنًا بذكره لربّه ﴿أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ﴾ ١، وينال من الفوائد والفضائل والثمار الكريمة اليانعة في الدنيا والآخرة ما لا يحصيه إلاَّ اللَّه تعالى.', false),
  ('فذِكر إلَهِ العرشِ سرًّا ومعلنًا … يُزِيلُ الشَّقَا والهَمَّ عنك ويَطردُ', false),
  ('ويجلبُ للخيراتِ دنيا وآجلًا … وإنْ يأتِك الوَسواسُ يومًا يشرَّدُ', false),
  ('باب آخر', true),
  ('فقد أخبرَ المختارُ يومًا لصحبه … بأنَّ كثيرَ الذِّكر في السَّبق مُفرِدُ', false),
  ('ووَصَّى معاذًا يَستَعين إلهه … على ذكرِه والشكر بالحسن يعبدُ', false),
];

void main() {
  testWidgets('selecting across paragraphs', (t) async {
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
      await BookMarks.I.load();
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('Scheherazade', ['assets/fonts/Scheherazade-Regular.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(393, 852) * 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/pick').createSync(recursive: true);
          File('peek/pick/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    final acts = <(int, int, int, String, String)>[];
    Future<void> page(double scale, bool dark) async {
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            key: ValueKey('$scale$dark'),
            debugShowCheckedModeBanner: false,
            theme: buildTheme(dark),
            builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
            home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                    appBar: AppBar(title: const Text('كتاب')),
                    body: BookScroll(
                        bookId: 'tst',
                        count: 1,
                        start: 0,
                        controller: ItemScrollController(),
                        positions: ItemPositionsListener.create(),
                        leafAt: (_) => const BookLeaf(_paras, ['١ الفوائد لابن القيم (ص: ١٢٧).'], 'الجزء 1 • صفحة 6'),
                        onAct: (pg, para, s, e, text, act) {
                          acts.add((para, s, e, text, act));
                          if (RegExp(r'^c\d$').hasMatch(act)) BookMarks.I.colour('tst', 'كتاب', pg, 'ص 6', para, s, e, text.trim(), int.parse(act.substring(1)));
                          if (act == 'clear') BookMarks.I.uncolour('tst', pg, para, s, e);
                          if (act == 'copy') Clipboard.setData(ClipboardData(text: text));
                        })))),
      ));
      await go(300);
    }

    // ---- as tall as it was: every stretch is the sum of its paragraphs and the spaces between them ----
    for (final scale in [1.0, 1.35]) {
      await page(scale, false);
      final runs = t.widgetList<SelectableText>(find.byType(SelectableText)).where((w) => w.textSpan != null).toList();
      expect(runs.length, 2, reason: 'two stretches, one under each heading');
      final w = t.getSize(find.byWidget(runs.first)).width;
      final style = runs.first.style!;
      double h(String s) {
        final tp = TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.rtl, textAlign: TextAlign.justify, textScaler: TextScaler.linear(scale))..layout(maxWidth: w);
        final v = tp.height;
        tp.dispose();
        return v;
      }

      final want = [h(_paras[1].$1) + 12 + h(_paras[2].$1) + 12 + h(_paras[3].$1), h(_paras[5].$1) + 12 + h(_paras[6].$1)];
      for (var i = 0; i < 2; i++) {
        final got = t.getSize(find.byWidget(runs[i])).height;
        // ignore: avoid_print
        print('HEIGHT scale $scale stretch $i: was ${want[i].toStringAsFixed(1)} now ${got.toStringAsFixed(1)}');
        expect((got - want[i]).abs() < 1.0, true, reason: 'stretch $i at $scale: $got against ${want[i]}');
      }
    }

    // ---- a selection from the middle of the first paragraph to the middle of the third ----
    await page(1.0, false);
    final first = find.byType(EditableText).first;
    final st = t.state<EditableTextState>(first);
    final text = st.textEditingValue.text;
    final p1 = _paras[1].$1, p2 = _paras[2].$1, p3 = _paras[3].$1;
    expect(text, '$p1\n\n$p2\n\n$p3');
    final from = p1.length - 20, to = p1.length + 2 + p2.length + 2 + 12;
    st.userUpdateTextEditingValue(st.textEditingValue.copyWith(selection: TextSelection(baseOffset: from, extentOffset: to)), SelectionChangedCause.longPress);
    await go(100);
    st.showToolbar();
    await go(400);
    await shot('1_board');
    for (final s in ['نسخ', 'مع العزو', 'اقتباس', 'مشاركة', 'نشر', 'تحديد الكل']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('إزالة التظليل'), findsNothing);
    // the board stands whole inside the screen
    final board = t.getRect(find.ancestor(of: find.text('اقتباس'), matching: find.byType(Material)).first);
    expect(board.left >= 8 && board.right <= 393 - 8 && board.top >= 8, true, reason: '$board');

    // copy: the words of the three paragraphs, each on its own line
    await t.tap(find.text('نسخ'));
    await go(300);
    expect(clip, '${p1.substring(p1.length - 20)}\n$p2\n${p3.substring(0, 12)}');
    expect(acts.last.$5, 'copy');

    // a colour: kept in each of the three paragraphs, where its words are
    Future<void> pick(int a, int b) async {
      final s2 = t.state<EditableTextState>(find.byType(EditableText).first);
      s2.userUpdateTextEditingValue(s2.textEditingValue.copyWith(selection: TextSelection(baseOffset: a, extentOffset: b)), SelectionChangedCause.longPress);
      await go(100);
      s2.showToolbar();
      await go(400);
    }

    await pick(from, to);
    acts.clear();
    await t.tap(find.bySemanticsLabel('تظليل أخضر'));
    await go(300);
    expect(acts.map((a) => (a.$1, a.$2, a.$3)).toList(), [(1, p1.length - 20, p1.length), (2, 0, p2.length), (3, 0, 12)]);
    expect(BookMarks.I.coloured('tst', 0).length, 3);
    await shot('2_coloured');

    // on coloured words the board offers to remove the colour, and removes it from every paragraph
    await pick(from + 3, to - 3);
    expect(find.text('إزالة التظليل'), findsOneWidget);
    await shot('3_board_on_colour');
    await t.tap(find.text('إزالة التظليل'));
    await go(300);
    expect(BookMarks.I.coloured('tst', 0), isEmpty);

    // «تحديد الكل» takes the whole stretch, and is then no longer offered
    await pick(5, 30);
    await t.tap(find.text('تحديد الكل'));
    await go(400);
    final all = t.state<EditableTextState>(find.byType(EditableText).first).textEditingValue.selection;
    expect((all.start, all.end), (0, text.length));

    // the dark page
    await page(1.0, true);
    await pick(from, to);
    await shot('4_dark');
  });
}
