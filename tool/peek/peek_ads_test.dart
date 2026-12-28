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
import 'package:smart_mushaf/ui/ads_dev.dart';

/// Draws the page of the developer's own link with made-up names, to be looked at before it goes out.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the link of the developer', (t) async {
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

    int ago(int h) => DateTime.now().millisecondsSinceEpoch - h * 3600000;

    final now = DateTime.now().millisecondsSinceEpoch;
    final c = AdCamp.of({'name': 'App-1', 'status': 'ENABLED', 'state': 'LEARNING', 'why': [], 'end': '2027-01-02', 'budget': 5, 'days': [
      {'d': '2026-12-28', 'v': 4210, 'c': 133, 'i': 41, 'm': 4.62}, {'d': '2026-12-29', 'v': 5104, 'c': 160, 'i': 52, 'm': 5.13}]});
    expect(c.got, 93);
    expect(c.runs, isTrue);
    expect(AdCamp.of({'status': 'ENABLED', 'state': 'PENDING'}).says, 'لم يبدأ بعد');
    expect(AdCamp.of({'status': 'ENABLED', 'state': 'NOT_ELIGIBLE', 'why': ['MOST_ADS_UNDER_REVIEW']}).says, 'في المراجعة عند جوجل');
    for (final dark in [false, true]) {
      AdsDevScreen.peek = (now - 25 * 60000, [c]);
      await open(const AdsDevScreen(), dark: dark);
      await save('ads${dark ? '_dark' : ''}');
    }
    AdsDevScreen.peek = (0, const []);
    await open(const AdsDevScreen());
    await save('ads_none');
  });
}
