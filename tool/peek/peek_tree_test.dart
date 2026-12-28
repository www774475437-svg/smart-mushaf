import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/quiet_fonts.dart';
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/new_ver.dart';
import 'package:smart_mushaf/ui/promo_dev.dart';
import 'package:smart_mushaf/ui/umrah.dart';
import 'package:smart_mushaf/ui/umrah_tree.dart';

/// Draws the developer's «من دعا من» and the word of a phone with little room left.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('who invited whom, and the low room word', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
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
      // outside the app's own binding a font opens as it always did
      var ran = false;
      await TibyanBinding.quietly(() async => ran = true);
      expect(ran, isTrue);
    });
    final key = GlobalKey();
    Future<void> open(Widget page, {bool dark = false}) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: page)),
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

    final now = DateTime.now().millisecondsSinceEpoch;
    DevLinks.peek = [('mutawwirk7x', 'مجموعة الهدى')];
    await DevLinks.I.load();
    UmrahTreeTab.peek = [
      TreeMan('a', 'اسم أول', 'اليمن', 'aaaa1', '', now - 9000000),
      TreeMan('b', 'اسم ثان', 'مصر', 'bbbb1', 'aaaa1', now - 4000000),
      TreeMan('c', 'المشارك 31', '', 'cccc1', 'aaaa1', now - 90000000),
      TreeMan('d', 'اسم رابع', 'المغرب', 'dddd1', 'aaaa1', now - 190000000),
      TreeMan('e', 'اسم خامس', 'العراق', 'eeee1', 'aaaa1', now - 290000000),
      TreeMan('f', 'اسم سادس', 'تونس', 'ffff1', 'bbbb1', now - 2000000),
      TreeMan('g', 'اسم سابع', 'اليمن', 'gggg1', 'bbbb1', now - 1000000),
      TreeMan('h', 'اسم ثامن', 'ليبيا', 'hhhh1', 'mutawwirk7x', now - 500000),
      TreeMan('i', 'اسم تاسع', '', 'iiii1', '', now - 400000),
    ];
    UmrahPeople.peekStats = const UmrahStats(all: 9, today: 4, week: 9, inDraw: 0, opens: 31, joins: 7, sharers: 2, unopened: 5, zero: 3, median: 100, gate: 25, steps: [7, 1, 1, 0, 0], lands: [('اليمن', 2)]);
    UmrahStatsScreen.peekTab = 1;
    for (final dark in [false, true]) {
      await open(const UmrahStatsScreen(), dark: dark);
      await save(dark ? 'tree_dark' : 'tree');
    }
    expect(find.text('اسم أول'), findsOneWidget);
    // the head under the two opens the rest, in the same page
    await t.tap(find.textContaining('أظهر الكل'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('اسم خامس'), findsOneWidget);
    // and one of them who brought others opens under his own row
    await t.tap(find.text('اسم ثان').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('اسم سابع'), findsNWidgets(2));
    await save('tree_open');
    UmrahStatsScreen.peekTab = 0;
    await open(const UmrahStatsScreen());
    await save('tree_numbers');
    UmrahTreeTab.peek = null;
    UmrahPeople.peekStats = null;

    // a phone with little room left
    peekLowRoom = 212 * 1024 * 1024;
    for (final dark in [false, true]) {
      await open(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => remindLowRoom(c), child: const Text('مساحة'))))), dark: dark);
      await t.tap(find.text('مساحة'));
      for (var k = 0; k < 6; k++) {
        await t.pump(const Duration(milliseconds: 150));
      }
      expect(find.text('مساحة هاتفك منخفضة'), findsOneWidget);
      await save(dark ? 'lowroom_dark' : 'lowroom');
    }
    peekLowRoom = null;
    await open(const SizedBox());
  });
}
