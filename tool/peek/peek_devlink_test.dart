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
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/ui/dev_link.dart';
import 'package:smart_mushaf/ui/readers_dev.dart';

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
    DevLinks.peek = [('mutawwirk7x', 'مجموعة الهدى'), ('mutawwirp3m', 'قناة الفوائد')];
    await DevLinks.I.load();
    DevLinks.I.hours = {'mutawwir': 48, 'mutawwirk7x': 48, 'mutawwirp3m': 6};
    DevLinkScreen.peek = (tree, hours, 0);
    await open(const DevLinkScreen());
    await save('devlink_presses');
    await open(const DevLinkScreen(mark: 'mutawwirk7x'));
    await save('devlink_named');
    await t.tap(find.textContaining('عادوا بعد'));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.text('مدة أخرى'));
    await t.pump(const Duration(milliseconds: 400));
    await save('devlink_hours');
    await open(const DevLinkScreen());
    await t.tap(find.text('أضف رابطًا'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await save('devlink_new');
    DevLinkScreen.peek = (tree, hours, 1);
    await open(const DevLinkScreen());
    // the names stand lower now that the link of the numbers has its card above them
    await t.drag(find.byType(ListView).first, const Offset(0, -180));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('اسم أول'));
    await t.pump();
    await t.tap(find.text('اسم ثان'));
    await t.pump();
    expect(find.text('اسم ثالث'), findsOneWidget);
    await save('devlink_names');
    await open(const DevLinkScreen(), dark: true);
    await save('devlink_dark');
    // those who came by his link, among the readers and by themselves
    final day = arenaDay();
    Map<String, dynamic> use(int first, int last, int days, List<int> on, {String v = '1.0.22', String n = '', int rd = 0, int ls = 0, int ts = 0}) =>
        {'u': n.isEmpty ? '' : 'u$n', 'n': n, 'o': 'android', 'm': 'هاتف', 'v': v, 'f': first, 'l': last, 'at': ago((day - last) * 24 + 1), 'dy': days, 'rd': rd, 'ls': ls, 'ts': ts,
          'h': {for (final d in on) 'd$d': {'r': 3, 'l': 2, 't': 0}}};
    final l = [
      ReaderUse.of('aaaaaaaaaaaaaaaaaaaa', use(day - 2, day, 3, [day, day - 1, day - 2], v: '@mutawwirk7x 1.0.22', rd: 94, ls: 117, ts: 5)),
      ReaderUse.of('bbbbbbbbbbbbbbbbbbbb', use(day, day, 1, [day], v: '@mutawwir 1.0.22', n: 'اسم أول', rd: 4)),
      ReaderUse.of('cccccccccccccccccccc', use(day - 1, day, 6, [day], rd: 31, ls: 22, ts: 19)),
      ReaderUse.of('dddddddddddddddddddd', use(day - 12, day - 4, 5, [day - 4, day - 5, day - 7], rd: 20, ls: 2)),
    ];
    expect(l[0].guest, isTrue);
    expect(l[0].ver, '1.0.22');
    expect(l[0].via, 'mutawwirk7x');
    expect(l[2].ver, '1.0.22');
    // what a guest's paper says of him, and how it is read back
    final gm = guestMark('mutawwirk7x', 49 * 3600000 + 5, '2026.12.175');
    expect(gm.length <= 24, isTrue);
    final kept = ReaderUse.of('e', {'v': gm});
    expect((kept.via, kept.ver, kept.back), ('mutawwirk7x', '2026.12.175', 49));
    final again = ReaderUse.of('e', {'v': guestMark('mutawwir', 0, '1.0.22')});
    expect((again.via, again.ver, again.back), ('mutawwir', '1.0.22', 0));
    // the letters stand in the order of the hours, and inside the span asked of the server
    String at(int h) => guestMark('mutawwirk7x', h * 3600000, '2026.12.75');
    for (var h = 1; h <= 1295; h++) {
      expect(at(h - 1).compareTo(at(h)) < 0, isTrue);
    }
    expect(at(5000).compareTo('@mutawwirk7x,') < 0 && at(0).compareTo('@mutawwirk7x ') > 0, isTrue);
    expect(isDevMark('mutawwirk7x'), isTrue);
    expect(isDevMark('mutawwirk7'), isFalse);
    expect(l[0].streak(day), 3);
    expect(l[2].streak(day), 1);
    expect(l[2].began(day), (5, true));
    expect(l[3].streak(day), 0);
    expect(l[2].guest, isFalse);
    ReadersSum.peek = const ReadersSum(all: 4, today: 3, known: 1, yesterday: 2, days: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3], now: [30, 12, 2], before: [10, 5, 1]);
    ReadersSum.peekList = l;
    DevGuests.peek = l.take(2).toList();
    for (final dark in [false, true]) {
      await open(const ReadersScreen(), dark: dark);
      await t.drag(find.byType(ListView), const Offset(0, -520));
      await t.pump(const Duration(milliseconds: 400));
      await save('guests_readers${dark ? '_dark' : ''}');
      await open(const DevGuestsScreen(joined: 4), dark: dark);
      await save('guests_list${dark ? '_dark' : ''}');
    }
  });
}
