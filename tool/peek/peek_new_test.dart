import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/books.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/support_badge.dart';

/// Draws the new pieces of this update, to be looked at before they go out.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

Future<void> shot(WidgetTester t, Widget w, String name, Size size, {List<String> images = const []}) async {
  final key = GlobalKey();
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Tajawal'),
    home: Material(child: Directionality(textDirection: TextDirection.rtl, child: RepaintBoundary(key: key, child: w))),
  ));
  await t.runAsync(() async {
    for (final n in images) {
      await precacheImage(AssetImage(n), key.currentContext!);
    }
  });
  await t.pumpAndSettle();
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('peek').createSync();
    File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

const frameImages = [
  'assets/images/frame/left.png',
  'assets/images/frame/mid.png',
  'assets/images/frame/crown.png',
  'assets/images/frame/right.png',
];

void main() {
  testWidgets('the frame of the page number', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await AppSettings.I.init();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
    });
    final col = pageColors(AppSettings.I.theme);
    Widget row(Color bg) => Container(
          color: bg,
          padding: const EdgeInsets.all(14),
          child: Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(height: 48, child: PageNumberBadge(page: 144, col: col, extra: '1/4 الحزب 15')),
            SizedBox(height: 48, child: PageNumberBadge(page: 2, col: col)),
            SizedBox(height: 34, child: PageNumberBadge(page: 604, col: col)),
          ]),
        );
    await shot(t, Column(mainAxisSize: MainAxisSize.min, children: [row(const Color(0xFFFDFBF6)), row(const Color(0xFF16150F))]), 'frame', const Size(393, 260),
        images: frameImages);
    // the marks of the supporters, small as beside a name and large
    await shot(
        t,
        Container(
          color: const Color(0xFFFDFBF6),
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (var l = 1; l <= 4; l++) SupportSeal(level: l, size: 56)]),
            const SizedBox(height: 16),
            Wrap(spacing: 14, runSpacing: 8, children: [
              for (var l = 1; l <= 4; l++)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Text('أبو عبد الرحمن', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 5),
                  SupportSeal(level: l, size: 16),
                ]),
            ]),
          ]),
        ),
        'seals',
        const Size(520, 180));
  });
}
