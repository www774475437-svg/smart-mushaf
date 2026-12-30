// ignore_for_file: invalid_use_of_visible_for_testing_member
// The developer's box: every page one touch away, nothing cut on a narrow phone; and the children's page.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/dev_alerts.dart';
import 'package:smart_mushaf/services/kids.dart';
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/durar_forum.dart';
import 'package:smart_mushaf/ui/kids_dev.dart';

void main() {
  testWidgets('the box and the children', (t) async {
    SharedPreferences.setMockInitialValues({
      'lang': 'ar',
      'kids_days': jsonEncode({'2026-12-28': [300, 3], '2026-12-30': [420, 2]}),
      'kids_done': jsonEncode({'a': 3, 'b': 2, 'c': 3}),
      'kids_code': '1234',
      'kids_locked': true,
      'kids_name': 'خالد',
      'kids_level': 2,
    });
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      await KidsStore.I.load();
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

    // what goes on the paper: numbers alone, and the paper stays within what the server takes
    final k = KidsStore.I.paper!;
    expect((k['n'], k['t'], k['d'], k['m'], k['p'], k['o'], k['v']), (3, 8, 2, 12, 1, 1, 2));
    expect(k['l'], KidsStore.dayNo(DateTime(2026, 12, 30)));
    expect(jsonEncode(k).contains('خالد'), false);
    expect({...UseTime.I.lately, 'k': k}.length < 16, true);
    final back = KidUse.of('x' * 20, {'at': 5, 'h': {'d20800': {'r': 1, 'l': 2, 't': 3}, 'k': k}});
    expect((back.stages, back.stars, back.coded, back.who.lately.length), (3, 8, true, 1));

    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').take(2).join(' '));
    addTearDown(() => FlutterError.onError = old);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.2);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/devbox').createSync(recursive: true);
          File('peek/devbox/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    DevBoxScreen.peek = true;
    DevNow.peek = const DevNow(app: 5321, appDay: 812, contest: 640, contestDay: 22, presses: 1200, joined: 310, inbox: 4, reports: 1, errs: 51);
    KidsSum.peek = const KidsSum(all: 42, today: 9, week: 30, coded: 18, locked: 7, stages: 610, stars: 1504, minutes: 2210, levels: [20, 15, 7], over: [31, 22, 9, 3, 1]);
    KidsSum.peekTop = [for (var i = 0; i < 4; i++) KidUse(ReaderUse(id: 'abc$i', name: i == 1 ? 'أبو خالد' : ''), stages: 104 - i * 17, stars: 290 - i * 40, days: 12 - i, minutes: 210 - i * 30, last: KidsStore.dayNo() - i, coded: i.isEven)];
    for (final (name, w, size, dark) in [('box', const DevBoxScreen() as Widget, const Size(393, 2300), false), ('box_small', const DevBoxScreen(), const Size(320, 2500), true), ('kids', const KidsDevScreen(), const Size(393, 1500), false), ('kids_small', const KidsDevScreen(), const Size(320, 1600), true)]) {
      t.view.physicalSize = size * 2;
      await t.pumpWidget(RepaintBoundary(
          key: key, child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: w))));
      for (var i = 0; i < 20; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 50));
      }
      await shot(name);
    }
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.toSet().take(4).join(' | '));
  });
}
