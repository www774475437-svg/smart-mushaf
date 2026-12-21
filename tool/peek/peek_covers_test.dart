import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/ui/covers.dart';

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
    home: Directionality(textDirection: TextDirection.rtl, child: RepaintBoundary(key: key, child: w)),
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
    await t.runAsync(() async {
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
  });
}
