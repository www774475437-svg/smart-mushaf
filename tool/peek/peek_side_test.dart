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
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/books.dart' show HintCard;
import 'package:smart_mushaf/ui/reader.dart';
import 'package:smart_mushaf/ui/tasmee.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

/// The mushaf on a phone lying on its side: two pages open, one page across the screen, and the page drawn closer.
void main() {
  testWidgets('the mushaf on a phone lying on its side', (t) async {
    SharedPreferences.setMockInitialValues({'hintsSeen': <String>['long_press', 'pinch', 'word', 'book_pinch', 'x']});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.startsWith('dev.flutter.pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await AppFonts.init();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
    });
    final key = GlobalKey();
    Future<void> snap(String n) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/side').createSync(recursive: true);
          File('peek/side/$n.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> rest(int n) async {
      for (var i = 0; i < n; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    Future<void> open(Size size, FakeViewPadding pad, int page, {Widget? at}) async {
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = pad;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          home: Directionality(textDirection: TextDirection.rtl, child: at ?? MushafScreen(page: page)),
        ),
      ));
      await rest(14);
      for (final x in t.widgetList<HintCard>(find.byType(HintCard)).toList()) {
        x.onClose?.call();
        AppSettings.I.closeHint(x.id);
      }
      await rest(3);
    }

    bool barsUp() => t.widgetList<GlassFade>(find.byType(GlassFade)).any((g) => g.from != Offset.zero && g.show);
    Future<void> both(Size size, String n) async {
      for (final up in [true, false]) {
        if (barsUp() != up) {
          await t.tapAt(Offset(size.width / 2, size.height * 0.42));
          await rest(6);
        }
        expect(barsUp(), up);
        await snap(up ? '${n}_bars' : n);
      }
    }

    addTearDown(t.view.reset);
    const phones = {
      'iphone': (Size(852, 393), FakeViewPadding(left: 118, right: 118, bottom: 42)),
      'samsung': (Size(846, 411), FakeViewPadding(top: 48)),
      'se': (Size(667, 375), FakeViewPadding()),
    };
    for (final e in phones.entries) {
      AppSettings.I.setNum('zoom', 100);
      AppSettings.I.setNum('spreadOff', 0);
      await open(e.value.$1, e.value.$2, 543);
      expect(t.takeException(), isNull);
      await both(e.value.$1, '${e.key}_two');
      if (e.key == 'iphone') {
        await open(e.value.$1, e.value.$2, 1);
        await both(e.value.$1, '${e.key}_first');
        await open(e.value.$1, e.value.$2, 603);
        await both(e.value.$1, '${e.key}_last');
      }
      AppSettings.I.setNum('spreadOff', 1);
      await open(e.value.$1, e.value.$2, 544);
      expect(t.takeException(), isNull);
      await both(e.value.$1, '${e.key}_one');
      AppSettings.I.setNum('spreadOff', 0);
      AppSettings.I.setNum('zoom', 150);
      await open(e.value.$1, e.value.$2, 544);
      expect(t.takeException(), isNull);
      await both(e.value.$1, '${e.key}_close');
    }
    AppSettings.I.setNum('zoom', 100);
    // reciting from memory, the phone on its side
    await open(phones['iphone']!.$1, phones['iphone']!.$2, 526, at: const TasmeeScreen(page: 526));
    await snap('tasmee_bars');
    await t.tapAt(const Offset(426, 180));
    await rest(5);
    await snap('tasmee');
    expect(t.takeException(), isNull);
    // reading downwards
    AppSettings.I.scrollMode = true;
    await open(phones['iphone']!.$1, phones['iphone']!.$2, 544);
    await both(phones['iphone']!.$1, 'down');
    AppSettings.I.scrollMode = false;
    await t.pumpWidget(const SizedBox());
    await rest(4);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
