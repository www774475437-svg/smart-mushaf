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
import 'package:smart_mushaf/ui/dev_link.dart';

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
    final tree = LinkTree.build([
      ('a', {'n': 'اسم أول', 'c': 'اليمن', 'r': 'aaaa1111', 'at': ago(5)}),
      ('b', {'n': 'اسم ثان', 'c': 'مصر', 'r': 'bbbb1111', 'at': ago(4)}),
      ('c', {'n': 'اسم ثالث', 'c': 'المغرب', 'r': 'cccc1111', 'at': ago(3)}),
      ('d', {'n': 'اسم رابع', 'c': 'السعودية', 'r': 'dddd1111', 'at': ago(2)}),
      ('e', {'n': 'اسم خامس', 'c': 'الجزائر', 'r': 'eeee1111', 'at': ago(30)}),
    ], [
      ('a', {'r': 'mutawwir', 'at': ago(5)}),
      ('b', {'r': 'aaaa1111', 'at': ago(4)}),
      ('c', {'r': 'bbbb1111', 'at': ago(3)}),
      ('x', {'r': 'mutawwir', 'at': ago(1)}),
      // two who name one another are not gone round for ever
      ('d', {'r': 'eeee1111', 'at': ago(2)}),
    ], 'mutawwir');
    expect(tree.kids['mutawwir']!.single.name, 'اسم أول');
    expect(tree.kids['bbbb1111']!.single.name, 'اسم ثالث');
    expect(tree.roots.length, 1);
    expect(tree.nameless['mutawwir'], 1);
    final n = DateTime.now();
    final hours = {for (final (i, v) in [3, 12, 41, 27, 8].indexed) DateTime(n.year, n.month, n.day, i): v};
    DevLinkScreen.peek = (tree, hours, 0);
    await open(const DevLinkScreen());
    await save('devlink_presses');
    DevLinkScreen.peek = (tree, hours, 1);
    await open(const DevLinkScreen());
    await t.tap(find.text('اسم أول'));
    await t.pump();
    await t.tap(find.text('اسم ثان'));
    await t.pump();
    expect(find.text('اسم ثالث'), findsOneWidget);
    await save('devlink_names');
    await open(const DevLinkScreen(), dark: true);
    await save('devlink_dark');
  });
}
