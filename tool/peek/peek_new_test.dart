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
          child: Row(children: [
            SizedBox(height: 48, child: PageNumberBadge(page: 144, col: col, extra: '1/4 الحزب 15')),
            const Spacer(),
            SizedBox(height: 48, child: PageNumberBadge(page: 2, col: col)),
            const SizedBox(width: 14),
            SizedBox(height: 34, child: PageNumberBadge(page: 604, col: col)),
          ]),
        );
    await shot(t, Column(mainAxisSize: MainAxisSize.min, children: [row(const Color(0xFFFDFBF6)), row(const Color(0xFF16150F))]), 'frame', const Size(393, 160),
        images: frameImages);
  });
}
