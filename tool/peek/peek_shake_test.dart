import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/services/dev_alerts.dart';
import 'package:smart_mushaf/ui/durar_account.dart';
import 'package:smart_mushaf/ui/durar_forum.dart';
import 'package:smart_mushaf/services/refs.dart';
import 'package:smart_mushaf/ui/about_screen.dart';
import 'package:smart_mushaf/ui/invite.dart';
import 'package:smart_mushaf/ui/umrah.dart';
import 'package:smart_mushaf/ui/help_screen.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';

/// Draws the page of the developer's own link with made-up names, to be looked at before it goes out.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the pane opened by shaking the phone, and its switch', (t) async {
    SharedPreferences.setMockInitialValues({});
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
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      try {
        final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
        for (final p in cfg['packages'] as List) {
          if ((p as Map)['name'] == 'cupertino_icons') {
            final root = Uri.parse(p['rootUri'] as String).toFilePath();
            await _font('packages/cupertino_icons/CupertinoIcons', ['$root/assets/CupertinoIcons.ttf']);
          }
        }
      } catch (_) {}
    });
    final key = GlobalKey();
    Future<void> open(Widget page, {bool dark = false}) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark),
          home: Directionality(textDirection: TextDirection.rtl, child: page),
        ),
      ));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
    }

    Future<void> save(String name) async {
      final e = t.takeException();
      if (e != null) debugPrint('PEEK $name: ${e.toString().split('\n').take(6).join(' | ')}');
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    for (final dark in [false, true]) {
      await open(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => tellByShake(c), child: const Text('هزّ'))))), dark: dark);
      await t.tap(find.text('هزّ'));
      for (var k = 0; k < 8; k++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      await save(dark ? 'shake_dark' : 'shake');
      expect(find.text('لا تفتحها بالهز'), findsOneWidget);
      await t.tapAt(const Offset(200, 40));
      for (var k = 0; k < 8; k++) {
        await t.pump(const Duration(milliseconds: 120));
      }
    }
    await open(const SettingsScreen());
    for (var k = 0; k < 6; k++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -350), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 500));
    }
    await save('shake_set');
  });
}
