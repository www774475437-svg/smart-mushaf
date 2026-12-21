import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/ui/covers.dart';
import 'package:smart_mushaf/ui/library.dart';
import 'package:smart_mushaf/ui/sf.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Draws the covers to pictures, to be looked at before they go into the app.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

Future<void> _shot(WidgetTester t, Widget w, String name, Size size) async {
  final key = GlobalKey();
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Tajawal'),
    home: Material(child: Directionality(textDirection: TextDirection.rtl, child: RepaintBoundary(key: key, child: w))),
  ));
  await t.pumpAndSettle();
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('peek').createSync();
    File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('covers', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await AppSettings.I.init();
      await _font('NotoNaskh', ['assets/fonts/NotoNaskh-Regular.ttf']);
      await _font('Ruqaa', ['assets/ruqaa/ArefRuqaa-Regular.ttf', 'assets/ruqaa/ArefRuqaa-Bold.ttf']);
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
    });
    await _shot(
        t,
        Container(
          color: const Color(0xFFF2F2F7),
          padding: const EdgeInsets.all(20),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            MushafCover(size: 300),
            SizedBox(width: 20),
            MushafCover(size: 110),
            SizedBox(width: 20),
            MushafCover(size: 54),
          ]),
        ),
        'mushaf',
        const Size(470, 340));
    final books = [
      ('صحيح البخاري', 'الطبعة السلطانية', 'البخاري', 'bukhari'),
      ('صحيح مسلم', 'تحقيق عبد الباقي', 'مسلم بن الحجاج', 'muslim'),
      ('رياض الصالحين', 'تحقيق الرسالة', 'النووي', 'riyad'),
      ('التبيان في آداب حملة القرآن', null, 'النووي', 'tibyan'),
      ('فقه الأدعية والأذكار', null, 'عبد الرزاق البدر', 'fiqh'),
      ('تفسير ابن كثير', null, 'ابن كثير', 'ibnkathir'),
      ('التفسير الميسر', null, 'مجمع الملك فهد', 'muyassar'),
      ('المقدمة الجزرية', 'طبعة المغني', 'ابن الجزري', 'jazariyya'),
    ];
    await _shot(
        t,
        Container(
          color: const Color(0xFFF2F2F7),
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 14, runSpacing: 16, children: [
            for (final b in books) ClassicCover(title: b.$1, edition: b.$2, author: b.$3, color: clothOf(b.$4), width: 104),
            for (final b in books.take(4)) ClassicCover(title: b.$1, color: clothOf(b.$4), width: 40),
          ]),
        ),
        'books',
        const Size(520, 600));
    await _shot(
        t,
        Builder(builder: (context) {
          final w = shelfCoverWidth(context);
          return Container(
            color: const Color(0xFFF2F2F7),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Shelf(title: 'كتب أهل العلم', count: '9', onAll: () {}, items: [
                for (final b in books.take(5))
                  ShelfBook(
                    cover: ClassicCover(title: b.$1, edition: b.$2, author: b.$3, color: clothOf(b.$4), width: w),
                    title: b.$1,
                    sub: b.$3,
                    state: b.$4 == 'muslim' ? 0 : 1,
                  ),
              ]),
              Shelf(title: 'أبواب أخرى', height: 150, items: [
                ShelfDoor(title: 'غريب القرآن والإعراب', sub: '2 كتب', colors: [clothOf('a'), clothOf('b'), clothOf('c')], onTap: () {}),
                ShelfDoor(title: 'الترجمات', sub: '41 ترجمة', colors: [clothOf('d'), clothOf('e'), clothOf('f')], mark: Sf.translate_rounded, onTap: () {}),
                ShelfDoor(title: 'التفاسير الصوتية', sub: 'في خانة استمع', colors: [clothOf('g'), clothOf('h'), clothOf('i')], onTap: () {}),
              ]),
              Shelf(title: 'الحفظ والمراجعة', height: 128, items: [
                ToolCard(icon: Sf.record_voice_over_rounded, tone: 7, title: 'الحفظ والتسميع', sub: 'التسميع بالصوت، واختبار الإخفاء', onTap: () {}),
                ToolCard(icon: Sf.flag_rounded, tone: 9, title: 'خطة الحفظ اليومية', sub: 'ورد كل يوم مع تذكير', onTap: () {}),
                ToolCard(icon: Sf.rule_rounded, tone: 8, title: 'أخطائي', sub: '6 آية تحتاج مراجعة', onTap: () {}),
              ]),
            ]),
          );
        }),
        'library',
        const Size(390, 760));
  });
}
