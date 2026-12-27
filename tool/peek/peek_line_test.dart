import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';
import 'package:smart_mushaf/ui/player.dart';
import 'package:smart_mushaf/ui/tasmee.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';
import 'package:smart_mushaf/ui/about_screen.dart';
import 'package:smart_mushaf/data/kutub.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/riwaya_hand.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/extras.dart';
import 'package:smart_mushaf/ui/hifz_extras.dart';
import 'package:smart_mushaf/ui/kutub.dart';
import 'package:smart_mushaf/ui/memorize.dart';
import 'package:smart_mushaf/ui/quiz.dart';
import 'package:smart_mushaf/ui/smart_tafsir.dart';
import 'package:smart_mushaf/ui/tests_hub.dart';

/// Draws the pages that were given a new look, whole as the phone shows them, to be looked at before
/// they go out. A page that cannot be drawn here says why and the others go on.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void _none(int g) {}

void main() {
  testWidgets('no line under the top buttons', (t) async {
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
      await QuranData.I.load();
      await MushafLayout.I.load();
      // these pictures are of the bar and the page's edges: the page is written at once, as before
      RiwayaHand.debugWrite = true;
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      // the app's marks are drawn from the icon set's own letters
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

    debugDisableShadows = false;
    for (final d in [false, true]) {
      final x = d ? '_dark' : '';
      await open(const NowPlayingPage(), dark: d);
      await save('line_play$x');
      await open(const TasmeeScreen(page: 87), dark: d);
      await save('line_tasmee$x');
      await open(const AboutScreen(), dark: d);
      await save('line_about$x');
    }
    AppSettings.I.setNum('zoom', 160);
    await open(const Scaffold(body: SafeArea(child: MushafLinesPage(page: 118, onLongPress: _none))));
    await save('zoom_head');
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -170));
    await t.pump(const Duration(milliseconds: 400));
    await save('zoom_mid');
    AppSettings.I.setNum('zoom', 100);
    debugDisableShadows = true;
  }, timeout: const Timeout(Duration(minutes: 3)));
}
