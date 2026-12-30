import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/lite.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/reader.dart';

/// The bars of the mushaf come in and leave evenly: no moment of their way differs from the one before it by a
/// jump (the frost used to come all at once at the end), in the five faces of the page.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the bars come and go evenly', (t) async {
    SharedPreferences.setMockInitialValues({});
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
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      for (final p in [70, 71]) {
        await MushafLayout.I.ensureFont(p);
      }
    });
    final st = AppSettings.I;
    final key = GlobalKey();
    Future<Uint8List> grab([String? name]) async => (await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          if (name != null) {
            final d = await img.toByteData(format: ui.ImageByteFormat.png);
            Directory('peek').createSync();
            File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
          }
          return (await img.toByteData())!.buffer.asUint8List();
        }))!;
    // the mean difference of two moments over the two bands the bars stand in
    double diff(Uint8List a, Uint8List b) {
      var sum = 0, n = 0;
      for (var y = 0; y < 852; y++) {
        if (y > 105 && y < 655) continue;
        for (var x = 0; x < 393; x += 2) {
          final o = (y * 393 + x) * 4;
          sum += (a[o] - b[o]).abs() + (a[o + 1] - b[o + 1]).abs() + (a[o + 2] - b[o + 2]).abs();
          n += 3;
        }
      }
      return sum / n;
    }

    Future<void> show(Widget Function() make) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ListenableBuilder(
          listenable: st,
          builder: (_, __) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: Directionality(textDirection: TextDirection.rtl, child: make())),
        ),
      ));
      await t.runAsync(() async {
        for (final n in ['frame/left', 'frame/mid', 'frame/crown', 'frame/right']) {
          await precacheImage(AssetImage('assets/images/$n.png'), key.currentContext!);
        }
      });
    }

    Lite.on.value = false;
    for (final (name, theme, tone) in [('day', ReadTheme.day, 0), ('white', ReadTheme.day, 1), ('silver', ReadTheme.day, 2), ('paper', ReadTheme.paper, 0), ('night', ReadTheme.night, 0)]) {
      st.theme = theme;
      st.setNum('dayTone', tone);
      await t.pumpWidget(const SizedBox());
      await show(() => MushafScreen(key: UniqueKey(), page: 70));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 300));
      }
      t.takeException();
      for (final way in ['out', 'in']) {
        await t.tapAt(const Offset(196, 420));
        await t.pump(const Duration(milliseconds: 400)); // the double tap is waited for
        final l = [await grab('bars_${name}_${way}_0')];
        for (var i = 1; i <= 24; i++) {
          await t.pump(const Duration(milliseconds: 16));
          l.add(await grab(i == 8 ? 'bars_${name}_${way}_8' : (i == 24 || i == 17 ? 'bars_${name}_${way}_$i' : null)));
        }
        final d = [for (var i = 1; i < l.length; i++) diff(l[i - 1], l[i])];
        // evenly: no jump at the end, where the frost used to come all at once
        expect(d.skip(12).reduce((a, b) => a > b ? a : b), lessThan(6), reason: '$name $way');
        expect(d.last, 0);
        debugPrint('BARS $name $way ${d.map((x) => x.toStringAsFixed(1)).join(' ')}');
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
