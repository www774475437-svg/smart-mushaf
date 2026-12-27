import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide MaterialPageRoute;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/ui/page_route.dart';

/// A page going back: the frames of its leaving, to be looked at. It must clear in one move, with no
/// moment where it stands smaller and whole.
Widget _page(String name, Color c) => Scaffold(
      backgroundColor: c,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 260, height: 120, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24))),
          const SizedBox(height: 20),
          Text(name, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
        ]),
      ),
    );

void main() {
  testWidgets('the way back', (t) async {
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    final key = GlobalKey();
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: ColoredBox(
        color: Colors.black,
        child: MaterialApp(navigatorKey: nav, debugShowCheckedModeBanner: false, home: _page('A', const Color(0xFFF1F0F5))),
      ),
    ));
    final shots = <ui.Image>[];
    Future<void> shot() async {
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        shots.add(await b.toImage(pixelRatio: 0.5));
      });
    }

    double scaleOfTop() {
      final e = find.byType(InPlacePage).evaluate().last;
      final tr = find.descendant(of: find.byWidget(e.widget), matching: find.byType(Transform)).evaluate().first.widget as Transform;
      return tr.transform.getMaxScaleOnAxis();
    }

    double opacityOfTop() {
      final e = find.byType(InPlacePage).evaluate().last;
      final op = find.descendant(of: find.byWidget(e.widget), matching: find.byType(Opacity)).evaluate().first.widget as Opacity;
      return op.opacity;
    }

    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => _page('B', const Color(0xFFE9F2EC))));
    await t.pump();
    final inn = <String>[];
    for (final ms in [0, 60, 60, 60, 80, 120, 120]) {
      await t.pump(Duration(milliseconds: ms));
      inn.add('${scaleOfTop().toStringAsFixed(3)}/${opacityOfTop().toStringAsFixed(2)}');
      await shot();
    }
    debugPrint('BACK in  (scale/opacity at 0,60,120,180,260,380,500): ${inn.join('  ')}');
    await t.pump(const Duration(milliseconds: 300));
    nav.currentState!.pop();
    await t.pump();
    final out = <String>[];
    for (final ms in [0, 40, 40, 40, 60, 80, 120]) {
      await t.pump(Duration(milliseconds: ms));
      if (find.byType(InPlacePage).evaluate().length > 1) {
        out.add('${scaleOfTop().toStringAsFixed(3)}/${opacityOfTop().toStringAsFixed(2)}');
      } else {
        out.add('gone');
      }
      await shot();
    }
    debugPrint('BACK out (scale/opacity at 0,40,80,120,180,260,380): ${out.join('  ')}');
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), null);
    await t.runAsync(() async {
      final w = shots.first.width, h = shots.first.height;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(Rect.fromLTWH(0, 0, (w + 6.0) * 7, (h + 6.0) * 2), Paint()..color = Colors.white);
      for (var i = 0; i < shots.length; i++) {
        c.drawImage(shots[i], Offset((i % 7) * (w + 6.0), (i ~/ 7) * (h + 6.0)), Paint());
      }
      final img = await rec.endRecording().toImage(((w + 6) * 7).round(), ((h + 6) * 2).round());
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('peek').createSync();
      File('peek/back_frames.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
