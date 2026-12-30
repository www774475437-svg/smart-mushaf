import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/services/readers_book.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/readers_dev.dart';

/// «القرّاء»: who has the app, who is new to it and who came back, the versions in people's hands and those behind
/// each number.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('who is new, who came back, and the versions', (t) async {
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
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      for (final p in [70, 71]) {
        await MushafLayout.I.ensureFont(p);
      }
    });
    final st = AppSettings.I;
    final key = GlobalKey();
    Future<void> snap(String name) async {
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull, reason: name);
    }

    Future<void> show(Widget Function() make) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ListenableBuilder(
          listenable: st,
          builder: (_, __) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: Directionality(textDirection: TextDirection.rtl, child: make())),
        ),
      ));
    }

    final d = arenaDay();
    final now = DateTime.now().millisecondsSinceEpoch;
    ReaderUse one(int i, {required String ver, required int first, required int last, required int days, String os = 'android', String name = ''}) => ReaderUse(
        id: 'abcdefghij01234567${i.toString().padLeft(2, '0')}', uid: name.isEmpty ? '' : 'u$i', name: name, os: os, phone: 'SM-A055F', ver: ver, first: first, last: last,
        at: now - (d - last) * 86400000 - i * 60000, days: days, read: 60 + i, listen: 20 + i, recite: i % 5);
    final people = [
      // the latest: 9 of them; six had the app before it was out, three began with it
      for (var i = 0; i < 6; i++) one(i, ver: '2026.12.88', first: d - 9, last: d, days: 6, name: i == 0 ? 'أحمد' : ''),
      for (var i = 6; i < 9; i++) one(i, ver: '2026.12.88', first: d, last: d, days: 1),
      // two older ones, one version being tried by two, one of the first numbering, one that says nothing
      for (var i = 9; i < 14; i++) one(i, ver: '2026.12.80', first: d - 5, last: d - 1, days: 3),
      for (var i = 14; i < 17; i++) one(i, ver: '2026.12.75', first: d - 60, last: d - 40, days: 2),
      one(17, ver: '2026.12.92', first: d - 8, last: d, days: 8, os: 'ios'),
      one(18, ver: '1.0.12', first: d - 20, last: d - 2, days: 4),
      one(19, ver: '', first: d - 20, last: d - 2, days: 4),
    ];
    ReadersBook.peek = people;
    ReadersSum.peek = const ReadersSum(all: 20, today: 10, known: 1, yesterday: 5, days: [0, 0, 0, 0, 0, 4, 1, 2, 4, 2, 4, 3, 5, 10], now: [328, 199, 10], before: [3954, 2371, 671], ios: 1, android: 19, gone7: 3, gone30: 3);
    ReadersSum.peekList = people;
    DayUse.peek = {d - 1: DayUse(count: 748, fresh: 611, left: 520, read: 3954, listen: 2371, recite: 671, at: d)};
    // the counting itself
    await ReadersBook.I.load();
    final b = ReadersBook.I;
    expect(b.fresh(d).length, 3);
    expect(b.back(d).length, 7);
    expect(b.having(d).length, 17);
    final vs = b.versions();
    expect(vs.map((v) => v.ver).toList(), ['2026.12.92', '2026.12.88', '2026.12.80', '2026.12.75', '1.0.12', '']);
    expect(ReadersBook.latest(vs)!.ver, '2026.12.88');
    expect(ReadersBook.moved(ReadersBook.latest(vs)!).length, 6);

    await show(() => const ReadersScreen());
    await snap('readers_1');
    expect(find.text('جدد اليوم'), findsOneWidget);
    await t.tap(find.text('قدامى عادوا اليوم'));
    await t.pump(const Duration(milliseconds: 400));
    await snap('readers_back');
    expect(find.byType(ReaderListScreen), findsOneWidget);
    expect(find.textContaining('7 أشخاص'), findsOneWidget);
    await t.pageBack();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await t.dragUntilVisible(find.text('النسخ في أيدي الناس'), find.byType(ListView).first, const Offset(0, -200));
    await t.drag(find.byType(ListView).first, const Offset(0, -260));
    await snap('readers_2');
    expect(find.text('معهم آخر نسخة'), findsOneWidget);
    await t.tap(find.text('2026.12.80'));
    await t.pump(const Duration(milliseconds: 400));
    await snap('readers_ver');
    expect(find.textContaining('5 أشخاص'), findsWidgets);
    expect(find.text('النسخة 2026.12.80'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
