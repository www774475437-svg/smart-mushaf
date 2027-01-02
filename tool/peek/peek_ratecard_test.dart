import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/services/rate_ask.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart' hide Icon;
import 'package:smart_mushaf/ui/promo_strip.dart';

/// «قيّم التطبيق» in the strip at the head of «تصفح», and when the phone's own card of stars is due.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  test('the card of stars comes late, to one who is there every day', () {
    const day = 86400000;
    final now = DateTime(2027, 1, 20).millisecondsSinceEpoch;
    bool d(int since, int days, {bool opening = false, int step = 0, bool child = false}) =>
        RateAsk.due(now: now, first: (now - since * day) ~/ 1000, step: step, days: days, opening: opening, child: child);
    // not in his first days, whatever he completes
    expect(d(2, 2), isFalse);
    expect(d(6, 6), isFalse);
    // after a week, for one who opened it on six of its days; after ten days, on five
    expect(d(7, 6), isTrue);
    expect(d(7, 5), isFalse);
    expect(d(10, 5), isTrue);
    expect(d(20, 4), isFalse, reason: 'one who hardly opens it is not asked');
    // at an opening only for one who is there daily and completed nothing
    expect(d(8, 8, opening: true), isFalse);
    expect(d(10, 8, opening: true), isTrue);
    expect(d(10, 7, opening: true), isFalse);
    // later: a month, two months, then every two
    expect(d(29, 20, step: 1), isFalse);
    expect(d(30, 20, step: 1), isTrue);
    expect(d(60, 20, step: 2), isTrue);
    expect(d(119, 20, step: 3), isFalse);
    expect(d(120, 20, step: 3), isTrue);
    // never a child
    expect(d(30, 30, child: true), isFalse);
  });

  testWidgets('the strip: rate the app', (t) async {
    final first = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5 * 86400;
    SharedPreferences.setMockInitialValues({'x_rvFirst': first});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('Ruqaa', ['assets/ruqaa/ArefRuqaa-Regular.ttf', 'assets/ruqaa/ArefRuqaa-Bold.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await _font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    expect(RateAsk.settled, isTrue);
    final key = GlobalKey();
    t.view.physicalSize = const Size(393, 300) * 3;
    t.view.devicePixelRatio = 3;
    final order = PromoStore.I.stripIds();
    var shot = false;
    for (var i = 0; i < order.length + 2 && !shot; i++) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(false),
            builder: (_, c) => Directionality(textDirection: TextDirection.rtl, child: c!),
            home: Scaffold(body: Padding(padding: const EdgeInsets.only(top: 40), child: PromoStrip(onTab: (_) {}, still: i)))),
      ));
      for (var k = 0; k < 4; k++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 300));
      }
      if (find.text('قيّم التطبيق لانتشاره').hitTestable().evaluate().isEmpty) continue;
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 3);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek/rate').createSync(recursive: true);
        File('peek/rate/strip.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      shot = true;
    }
    expect(shot, isTrue, reason: 'the card stands in the strip');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
  });
}
