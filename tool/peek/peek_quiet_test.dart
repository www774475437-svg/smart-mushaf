// ignore_for_file: invalid_use_of_visible_for_testing_member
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
import 'package:smart_mushaf/ui/new_ver.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';

/// The app's quiet word about the phone (little room, the light way): small, over the bar, dims nothing and goes by
/// itself. And two presses that come together on a window close that window alone.
void main() {
  testWidgets('the quiet word about the phone', (t) async {
    SharedPreferences.setMockInitialValues({'seenWelcome': true, 'lang': 'ar', 'x_permAsked': 1});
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
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    
    Future<void> rest(int n) async {
      for (var i = 0; i < n; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 200));
        t.takeException();
      }
    }

    Future<void> shot(String n) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.4);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/$n.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    late BuildContext at;
    Future<void> open(bool dark) async {
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: ValueKey(dark),
          theme: ThemeData(fontFamily: 'Tajawal', brightness: dark ? Brightness.dark : Brightness.light, scaffoldBackgroundColor: dark ? Colors.black : const Color(0xFFF2F2F7)),
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: Builder(builder: (c) {
                at = c;
                return const SettingsScreen();
              })),
        ),
      ));
      await rest(4);
    }

    for (final dark in [false, true]) {
      await open(dark);
      peekLowRoom = 495 * 1024 * 1024;
      final said = remindLowRoom(at);
      await rest(8);
      await said;
      await rest(6);
      expect(find.text('مساحة هاتفك منخفضة'), findsOneWidget);
      expect(find.byType(ModalBarrier).evaluate().length, lessThanOrEqualTo(1), reason: 'the page behind is not dimmed');
      final h = t.getSize(find.byType(QuietCard)).height;
      // ignore: avoid_print
      print('QUIET card height $h');
      expect(h, lessThan(110));
      await shot(dark ? 'quiet_dark' : 'quiet');
      await rest(45);
      expect(find.text('مساحة هاتفك منخفضة'), findsNothing, reason: 'it goes by itself');
      peekLowRoom = null;
    }
    // the light way: asked by the same card, and his answer is kept
    askLite(at);
    await rest(8);
    expect(find.text('هل تريد تشغيل الوضع الخفيف؟'), findsOneWidget);
    await shot('quiet_lite');
    await t.tap(find.text('شغّله'));
    await rest(6);
    expect(find.text('هل تريد تشغيل الوضع الخفيف؟'), findsNothing);

    // two presses in one breath
    final nav = Navigator.of(at);
    nav.push(MaterialPageRoute<(int, bool)>(builder: (_) => const Scaffold(body: Text('الصفحة التي تحتها'))));
    await rest(4);
    final got = showDialog<bool>(
      context: nav.context,
      builder: (x) => GlassDialog(title: const Text('سؤال'), actions: [FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('نعم'))]),
    );
    await rest(4);
    final p = t.getCenter(find.text('نعم'));
    final a = await t.startGesture(p, pointer: 7);
    await a.up();
    final b = await t.startGesture(p, pointer: 8);
    await b.up();
    await rest(5);
    expect(t.takeException(), isNull);
    expect(await got, isTrue);
    expect(find.text('الصفحة التي تحتها'), findsOneWidget, reason: 'the page under the window stays');
    await t.pumpWidget(const SizedBox());
    await rest(3);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
