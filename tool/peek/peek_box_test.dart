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

    await umrah('gate');
    await umrah('gate_dark', dark: true);
    UmrahPeople.peekAll = 1284;
    Refs.peekInviter = 'أحمد';
    await umrah('gate_by');
    Refs.peekInviter = null;
    Refs.peekOld = const Old('x', 'أحمد', 'اليمن', 25, true);
    await umrah('gate_old');
    Refs.peekOld = null;
    // he has just joined from the invitation: his number, and his name to add or pass
    SharedPreferences.setMockInitialValues({'umrahJoined': true, 'umrahNo': 25, 'refFresh': true, 'refFirst': DateTime.now().millisecondsSinceEpoch});
    umrahJustJoined = true;
    await umrah('fill');
    expect(find.text('أنت المشارك رقم 25'), findsOneWidget);
    await t.tap(find.text('تخطَّ'));
    for (var k = 0; k < 8; k++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await save('joined');
    // opened again: his page, and no asking of the name
    await umrah('joined_again');
    expect(find.text('تخطَّ'), findsNothing);
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 500));
    await save('joined_low');
    await t.pump(const Duration(milliseconds: 200));
    await t.drag(find.byType(ListView).first, const Offset(0, 300));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('أضف اسمك وبلدك إن شئت'), warnIfMissed: false);
    for (var k = 0; k < 6; k++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await save('name_edit');
    await open(const AboutScreen());
    await save('about');
    await open(const LegalScreen());
    await save('legal');
    await open(const Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(20), child: SignInPane(line: 'ادخل بحسابك فيُحفظ تقدّمك.')))));
    await t.runAsync(() async {
      for (final a in ['assets/images/logo.png', 'assets/images/google_g.png']) {
        await precacheImage(AssetImage(a), t.element(find.byType(SignInPane)));
      }
    });
    await t.pump(const Duration(milliseconds: 300));
    await save('signin');
    await open(const Scaffold(body: SizedBox.expand()));
    unawaited(showInvite(t.element(find.byType(Scaffold).first), 'أحمد الزوقري'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var k = 0; k < 6; k++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await save('invite');
    // one who has registered sees the whole page
    SharedPreferences.setMockInitialValues({'umrahName': 'اسم أول', 'umrahBySkip': true});
    DevBoxScreen.peek = true;
    DevNow.peek = const DevNow(app: 437, appDay: 61, contest: 168, contestDay: 23, presses: 212, joined: 14, inbox: 3, reports: 1, errs: 2);
    DevAlerts.peekWords = [(DateTime.now().millisecondsSinceEpoch, '400 شخص يستعملون التطبيق'), (DateTime.now().millisecondsSinceEpoch - 86400000, '100 شخص انضموا إلى المسابقة')];
    await open(const DevBoxScreen());
    await save('box');
    await t.drag(find.byType(ListView).first, const Offset(0, -620));
    await t.pump(const Duration(milliseconds: 400));
    await save('box2');
    await open(const DevBoxScreen(), dark: true);
    await save('box_dark');
    await open(const DevBoxScreen());
    await t.enterText(find.byType(TextField).first, 'مسابقة');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('إحصاءات المسابقة'), findsOneWidget);
    expect(find.text('المشرفون'), findsNothing);
    await save('box_find');
    // the round numbers: nothing at the first look, one word when the next is reached, and never twice
    final a = await DevAlerts.take(168, 437);
    expect(a, isEmpty);
    expect((await DevAlerts.take(199, 499)), isEmpty);
    expect((await DevAlerts.take(201, 499)).single, '200 شخص انضموا إلى المسابقة');
    expect((await DevAlerts.take(205, 501)).single, '500 شخص يستعملون التطبيق');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
