// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/main.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/umrah.dart';

/// «الجوائز» comes in from the bar as the other sections come: whole from its first moment and in its place,
/// getting clear in the same time; and come back to, it is as it was left, its number not counted anew.
void main() {
  testWidgets('the prizes page comes in as a section', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'seenWelcome': true, 'lang': 'ar', 'x_permAsked': 1,
      'umrahJoined': true, 'umrahName': 'أحمد', 'umrahLand': 'اليمن', 'umrahNo': 12, 'umrahCnt': '9,2', 'umrahPts': 630,
      'umrahLate': '[["محاسن","سوريا"],["فريدة","اليمن"],["أحمد الطيب","مصر"],["سالي","مصر"],["جويرية","اليمن"],["لقمان","سوريا"]]',
      'umrahLateAt': now, 'umrahLateN': 594,
    });
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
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
      final l = FontLoader('Tajawal');
      for (final f in ['Regular', 'Bold']) {
        l.addFont(Future.value(ByteData.view(File('assets/fonts/Tajawal-$f.ttf').readAsBytesSync().buffer)));
      }
      await l.load();
    });
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    bindUmrahTab();
    await t.pumpWidget(RepaintBoundary(key: key, child: const SmartMushafApp()));
    t.takeException();
    Future<void> rest(int n) async {
      for (var i = 0; i < n; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 200));
        t.takeException();
      }
    }

    await rest(4);
    navRequest.value = 0;
    await rest(30); // the page is made ready at rest
    double least() {
      var o = 1.0;
      for (final e in find.descendant(of: find.byType(UmrahScreen), matching: find.byType(Opacity)).evaluate()) {
        final w = e.widget as Opacity;
        // the names passing over the picture are faint by their own order
        if (e.findAncestorWidgetOfExactType<IgnorePointer>() != null) continue;
        if (w.opacity < o) o = w.opacity;
      }
      return o;
    }

    Future<void> shot(String n) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/$n.png').writeAsBytesSync(d!.buffer.asUint8List());
        });

    double fade() => t.widgetList<FadeTransition>(find.ancestor(of: find.byType(UmrahScreen), matching: find.byType(FadeTransition))).map((f) => f.opacity.value).reduce((a, b) => a < b ? a : b);
    for (final time in [1, 2]) {
      onUmrahTab!();
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      t.takeException();
      expect(find.byType(UmrahScreen), findsOneWidget);
      expect(find.textContaining('4,630').evaluate().length + find.textContaining('3,630').evaluate().length, greaterThan(0), reason: 'his score in the first moment, time $time');
      expect(least(), 1.0, reason: 'no piece comes by itself, time $time');
      expect(fade(), inInclusiveRange(0.29, 0.6));
      await shot('section_${time}_a');
      await t.pump(const Duration(milliseconds: 60));
      await shot('section_${time}_b');
      await t.pump(const Duration(milliseconds: 160));
      expect(fade(), 1.0);
      if (time == 2) expect(find.text('594'), findsOneWidget, reason: 'the number is not counted anew');
      await rest(8);
      await shot('section_${time}_c');
      t.takeException();
      umrahRoute!.navigator!.removeRoute(umrahRoute!);
      navRequest.value = 2;
      await rest(3);
      expect(find.byType(UmrahScreen), findsNothing);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 90));
    t.takeException();
  });
}
