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
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/ui/umrah.dart';

/// Draws the page of the developer's own link with made-up names, to be looked at before it goes out.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the pane of registering and the box of the developer', (t) async {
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

    UmrahPeople.peek = [('اسم أول', 'اليمن'), ('اسم ثان', 'مصر'), ('اسم ثالث', 'المغرب'), ('اسم رابع', ''), ('اسم خامس', 'العراق'), ('اسم سادس', 'السعودية')];
    UmrahPeople.peekAll = 7;
    UmrahPeople.peekCount = (0, 0);
    SignInMarks.peekApple = true;
    Future<void> umrah(String name, {bool dark = false}) async {
      await open(const UmrahScreen(), dark: dark);
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/images/kaaba.webp'), t.element(find.byType(UmrahScreen)));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await t.pump(const Duration(milliseconds: 700));
      await t.pump(const Duration(milliseconds: 900));
      await save(name);
    }

    // «المشاركون»: every name on the page itself, and those who joined by his link in green
    SharedPreferences.setMockInitialValues({'umrahJoined': true, 'umrahNo': 25, 'refFirst': DateTime.now().millisecondsSinceEpoch});
    MyGuests.peek = {'اسم ثان', 'اسم خامس'};
    MyGuests.peekPeople = const [('اسم ثان', 'مصر'), ('اسم خامس', 'العراق'), ('المشارك 31', ''), ('اسم سابع', 'اليمن'), ('اسم ثامن', 'تونس')];
    UmrahPeople.peekCount = (9, 5);
    for (final dark in [false, true]) {
      await umrah('x', dark: dark);
      await save(dark ? 'people_mine_dark' : 'people_mine');
      await t.drag(find.byType(ListView).first, const Offset(0, -420));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('المشاركون').first, warnIfMissed: false);
      for (var k = 0; k < 6; k++) {
        await t.pump(const Duration(milliseconds: 150));
      }
      await save(dark ? 'people_all_dark' : 'people_all');
      // before the contest's last two weeks the list of those in the draw is kept back (the developer alone sees it): his guests show once, in «المشاركون»
      expect(find.text('دخلوا السحب'), findsNothing);
      expect(find.text('انضم عن طريقك'), findsNWidgets(2));
    }
    // in its last two weeks the list of those in the draw comes out, above the participants
    final was = PromoStore.I.ends;
    final near = DateTime.now().add(const Duration(days: 12));
    PromoStore.I.ends = '${near.year}-${near.month.toString().padLeft(2, '0')}-${near.day.toString().padLeft(2, '0')}';
    await umrah('x', dark: false);
    await t.drag(find.byType(ListView).first, const Offset(0, -420));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('المشاركون').first, warnIfMissed: false);
    for (var k = 0; k < 6; k++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await save('people_lastweek');
    expect(find.text('دخلوا السحب'), findsOneWidget);
    PromoStore.I.ends = was;
    MyGuests.peek = null;
    MyGuests.peekPeople = null;
    await open(const SizedBox());
  });
}
