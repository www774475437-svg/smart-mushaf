import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/riwaya.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/riwaya_reader.dart';

/// Draws pages of the other readings as the app shows them.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('riwaya pages', (t) async {
    SharedPreferences.setMockInitialValues({});
    RiwayaBook? w, s;
    await t.runAsync(() async {
      await AppSettings.I.init();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      for (final id in ['warsh', 'shouba']) {
        if (!File('rw/$id.ttf').existsSync()) continue;
        await _font('RW_$id', ['rw/$id.ttf']);
        final b = parseRiwayaBook(<Object>[id, File('rw/$id.json.gz').readAsBytesSync()]);
        if (id == 'warsh') w = b; else s = b;
      }
    });
    final col = pageColors(AppSettings.I.theme);
    for (final (b, pages) in [(w, [1, 3, 106, 604]), (s, [3, 293])]) {
      if (b == null) continue;
      for (final p in pages) {
        final key = GlobalKey();
        t.view.physicalSize = const Size(393, 790) * 3;
        t.view.devicePixelRatio = 3;
        await t.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Tajawal'),
          home: Material(
            color: col.bg,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(key: key, child: RiwayaPage(book: b, page: p, col: col)),
            ),
          ),
        ));
        await t.runAsync(() async {
          for (final n in ['left', 'mid', 'crown', 'right']) {
            await precacheImage(AssetImage('assets/images/frame/$n.png'), key.currentContext!);
          }
        });
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final r = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await r.toImage(pixelRatio: 2);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/rw_${b.id}_$p.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
      }
    }
  });
}
