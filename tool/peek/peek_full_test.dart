// ignore_for_file: invalid_use_of_visible_for_testing_member
// «المشاهدة» on the whole screen of a phone: it comes when the screen has turned, its buttons stand inside the phone's
// corners, and it leaves upright.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/player.dart';
import 'package:smart_mushaf/ui/sf.dart' show Icon;
import 'package:smart_mushaf/ui/stage_controls.dart';

void main() {
  testWidgets('the whole screen of a phone', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    final asked = <List<dynamic>>[];
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel == 'flutter/platform') {
        final c = const JSONMethodCodec().decodeMethodCall(message);
        if (c.method == 'SystemChrome.setPreferredOrientations') asked.add(c.arguments as List<dynamic>);
      }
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
      try {
        await Reciters.I.init();
      } catch (_) {}
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    const up = Size(393, 852), side = Size(852, 393);
    void upright() {
      t.view.physicalSize = up * 2;
      t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      t.view.viewPadding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    }

    void onSide() {
      t.view.physicalSize = side * 2;
      t.view.padding = const FakeViewPadding(left: 59 * 2, right: 59 * 2, bottom: 21 * 2);
      t.view.viewPadding = const FakeViewPadding(left: 59 * 2, right: 59 * 2, bottom: 21 * 2);
    }

    t.view.devicePixelRatio = 2;
    upright();
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/full').createSync(recursive: true);
          File('peek/full/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
        await t.pump(const Duration(milliseconds: 20));
        t.takeException();
      }
    }

    late BuildContext ctx;
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          home: Directionality(textDirection: TextDirection.rtl, child: Builder(builder: (c) {
            ctx = c;
            return const Scaffold(body: Center(child: Text('الصفحة')));
          }))),
    ));
    await go(100);
    double seen() => t.widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity)).where((w) => w.child is RotatedBox || w.child is LayoutBuilder).first.opacity;
    openWatchFull(ctx);
    await go(300);
    // asked to turn at once; nothing of the picture shows while the screen stands upright
    expect(asked.last, ['DeviceOrientation.landscapeRight', 'DeviceOrientation.landscapeLeft']);
    expect(seen(), 0);
    await shot('0_waiting');
    // the phone turns its screen: the picture comes, unturned, and fills it
    onSide();
    await go(400);
    expect(seen(), 1);
    expect(find.byType(RotatedBox), findsNothing);
    // the buttons show
    final ov = t.state<StageOverlayState>(find.byType(StageOverlay));
    ov.show();
    await go(400);
    await shot('1_side');
    // every button stands inside the phone's sides (59 each) and above its line (21)
    for (final e in find.descendant(of: find.byType(StageOverlay), matching: find.byType(Icon)).evaluate()) {
      final b = e.renderObject as RenderBox;
      final r = b.localToGlobal(Offset.zero) & b.size;
      expect(r.left >= 59 && r.right <= 852 - 59 && r.bottom <= 393 - 21, isTrue, reason: 'a mark at $r');
    }
    // the way out: under black, upright is asked for, and the page goes when the screen stands
    await t.tap(find.byTooltip('تصغير'));
    await go(420);
    expect(asked.last, ['DeviceOrientation.portraitUp']);
    expect(find.byType(StageOverlay), findsOneWidget);
    upright();
    await go(500);
    expect(find.byType(StageOverlay), findsNothing);
    await shot('2_back');
    // free again a moment later
    await go(900);
    expect(asked.last, isEmpty);

    // a phone that does not turn is not left under black: the picture comes turned
    asked.clear();
    openWatchFull(ctx);
    await go(1200);
    expect(seen(), 1);
    expect(find.byType(RotatedBox), findsOneWidget);
    await shot('3_not_turned');
    // and the phone's own way back leaves it too
    await t.binding.handlePopRoute();
    await go(1200);
    expect(find.byType(StageOverlay), findsNothing);
    await go(900);
    expect(asked.last, isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
