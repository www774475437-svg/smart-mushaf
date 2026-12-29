import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/kalima.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/kalima.dart';

/// The face of «كلمة في صورة» (its door and the head of its page), and the bar's lens going on from one bar
/// to the next.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the face of the section, and the lens across bars', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
    });
    KalimaStore.debugOn = true;
    KalimaStore.debugBytes = (it) async => Uint8List(0);
    KalimaStore.debugDir = Directory.systemTemp.createTempSync('kal');
    final key = GlobalKey();
    Future<void> show(Widget child, {bool dark = false, double h = 852}) async {
      t.view.physicalSize = Size(393, h) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: child)),
      ));
      await t.runAsync(() async {
        for (final n in ['title_a', 'title_b']) {
          await precacheImage(AssetImage('assets/kalima/$n.png'), key.currentContext!);
        }
      });
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
    }

    Future<void> snap(String name) async {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 3);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull, reason: name);
    }

    await show(Scaffold(body: ListView(padding: const EdgeInsets.only(top: 70), children: const [KalimaDoor(), Padding(padding: EdgeInsets.all(16), child: KalimaBanner(hero: true))])), h: 420);
    expect(find.byType(KalimaBanner), findsNWidgets(2));
    await snap('kalima_face');
    await t.runAsync(() => KalimaStore.I.load());
    await show(const KalimaScreen());
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(KalimaBanner), findsOneWidget);
    expect(find.byType(KalimaMark), findsOneWidget);
    await snap('kalima_page');

    // ---- the bar: a press, and the next bar going on with the same flight ----
    var sel = kTabBrowse;
    Widget bar(Key k, int s) => Scaffold(
          backgroundColor: const Color(0xFFF2F2F7),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: StatefulBuilder(builder: (c, set) => NavPill(key: k, selected: s == -1 ? sel : s, onTap: (i) => set(() => sel = i), onSearch: () {})),
          ),
        );
    await show(bar(const ValueKey('a'), -1), h: 200);
    navFlight.value = null;
    await t.tap(find.text('استمع'));
    await t.pump(const Duration(milliseconds: 34));
    expect(navFlight.value?.$1, kTabBrowse);
    expect(navFlight.value?.$2, kTabListen);
    expect(sel, kTabListen);
    // another bar takes its place two frames later (the mushaf's own, or the one over an opened page)
    t.view.physicalSize = const Size(393, 200) * 3;
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: Directionality(textDirection: TextDirection.rtl, child: bar(const ValueKey('b'), kTabListen))),
    ));
    await snap('bar_join_0');
    await t.pump(const Duration(milliseconds: 120));
    await snap('bar_join_1');
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await snap('bar_join_2');
    // a flight long past is not taken up by a bar that shows later
    await show(bar(const ValueKey('c'), kTabLibrary), h: 200);
    await t.pump(const Duration(seconds: 1));
    await snap('bar_rest');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
