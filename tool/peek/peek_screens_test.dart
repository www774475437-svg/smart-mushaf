import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/stage_controls.dart';

/// The pane that tells how what is watched is shown on another screen: upright and on its side, before the
/// picture reaches it and after; nothing of it is cut.
void main() {
  testWidgets('the ways to another screen', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await AppSettings.I.init();
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 2;
    for (final (name, w, h, dark) in [('up', 375.0, 812.0, false), ('side', 780.0, 360.0, true)]) {
      t.view.physicalSize = Size(w, h) * 2;
      final key = GlobalKey();
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showScreens(c), child: const Text('x'))))),
          ),
        ),
      ));
      await t.tap(find.text('x'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      expect(t.takeException(), isNull);
      expect(find.text('الصورة والصوت على شاشة أخرى'), findsOneWidget);
      expect(find.byType(ScreensPane), findsOneWidget);
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/screens_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      await t.ensureVisible(find.text('اختر السماعة'));
      await t.tap(find.text('اختر السماعة'));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ScreensPane), findsNothing);
    }
    await t.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: ScreensPane(onClose: () {}, peek: true)))));
    expect(find.textContaining('الصورة تظهر الآن'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
