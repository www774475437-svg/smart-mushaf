// The sections behind the one shown rest, the page fonts open by the helper that stays, and the faults in three sections.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/services/err_log.dart';
import 'package:smart_mushaf/services/lite.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/promo_dev.dart';

class _Spin extends StatefulWidget {
  const _Spin();
  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 3));
  late final Endless e = Endless(c);
  @override
  void initState() {
    super.initState();
    e;
  }

  @override
  void dispose() {
    e.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (_, __) => SizedBox(width: 10 + c.value, height: 10));
}

void main() {
  testWidgets('a section behind rests, and wakes when shown', (t) async {
    Lite.on.value = false;
    Widget app(int i, bool rest) => Directionality(
          textDirection: TextDirection.rtl,
          child: IndexedStack(index: i, children: [
            const SizedBox(),
            rest ? const TickerMode(enabled: false, child: _Spin()) : const _Spin(),
          ]),
        );
    // as it was: the hidden section's motion asks for frame after frame
    await t.pumpWidget(app(0, false));
    await t.pump(const Duration(milliseconds: 100));
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    // as it is now: nothing asks for a frame
    await t.pumpWidget(app(0, true));
    await t.pump(const Duration(milliseconds: 100));
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    // shown again, it moves
    await t.pumpWidget(app(1, false));
    await t.pump(const Duration(milliseconds: 100));
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    final st = t.state<_SpinState>(find.byType(_Spin));
    final was = st.c.value;
    await t.pump(const Duration(milliseconds: 300));
    expect(st.c.value, isNot(was));
    // the light way holds the endless motion still, and lets it go again
    Lite.on.value = true;
    await t.pump(const Duration(milliseconds: 100));
    expect(st.c.isAnimating, isFalse);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    Lite.on.value = false;
    await t.pump(const Duration(milliseconds: 100));
    expect(st.c.isAnimating, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  test('the helper opens every font to the very bytes it had', () async {
    final dir = Directory('assets/qcf');
    final pages = [1, 2, 3, 50, 293, 300, 301, 302, 303, 604].where((p) => File('${dir.path}/p$p.ttf').existsSync() && File('${dir.path}/p$p.ttf.gz').existsSync()).toList();
    expect(pages, isNotEmpty);
    final sw = Stopwatch()..start();
    // many at once, as when the pages are turned quickly
    final out = await Future.wait([for (final p in [...pages, ...pages.reversed]) openPackedFont(File('${dir.path}/p$p.ttf.gz').readAsBytesSync())]);
    final first = sw.elapsedMilliseconds;
    var k = 0;
    for (final p in [...pages, ...pages.reversed]) {
      expect(out[k++], File('${dir.path}/p$p.ttf').readAsBytesSync(), reason: 'page $p');
    }
    sw.reset();
    for (final p in pages) {
      await openPackedFont(File('${dir.path}/p$p.ttf.gz').readAsBytesSync());
    }
    // ignore: avoid_print
    print('fonts: first ${pages.length * 2} in $first ms, then ${pages.length} one by one in ${sw.elapsedMilliseconds} ms');
    // a file that is no font does not hang the page: the old way answers (with its own error)
    Object? err;
    try {
      await openPackedFont(Uint8List.fromList([1, 2, 3, 4])).timeout(const Duration(seconds: 20));
    } catch (e) {
      err = e;
    }
    expect(err, isNotNull);
    expect(err is! Exception || '$err'.contains('Timeout') == false, isTrue);
    // and the helper is still there for the next page
    expect(await openPackedFont(File('${dir.path}/p${pages.first}.ttf.gz').readAsBytesSync()), File('${dir.path}/p${pages.first}.ttf').readAsBytesSync());
  });

  test('the grade of a fault', () {
    expect(errGrade('تأخر الرسم في قسم «المصحف»'), 2);
    expect(errGrade('تأخر الرسم'), 2);
    expect(errGrade('توقف التطبيق وهو مفتوح • أنهاه النظام'), 0);
    expect(errGrade('Null check operator used on a null value'), 0);
    expect(errGrade('توقفت صفحة المحرر وحدها وبقي التطبيق'), 1);
    expect(errGrade('اسأل تبيان لم يُجب: 3'), 1);
  });

  testWidgets('the faults in three sections', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      final l = FontLoader('Tajawal');
      for (final f in ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']) {
        l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
      }
      await l.load();
    });
    final at = DateTime(2026, 12, 28, 19, 50).millisecondsSinceEpoch;
    // one of them came from a reader with an account: the developer can write to him
    ErrLog.who['d'] = 'reader1';
    ErrsScreen.peek = [
      ('a', 'تأخر الرسم', 'TasmeeScreen', 'TECNO TECNO KI7 • Android 13', '2026.12.75', 86, at),
      ('b', 'تأخر الرسم في قسم «المصحف»', 'بناء 9 • رسم 61 مللي', 'samsung SM-A055F • Android 14', '2026.12.80', 274, at),
      ('c', 'تأخر الرسم', 'UmrahScreen', 'samsung SM-A055F • Android 14', '2026.12.75', 51, at),
      ('d', 'توقف التطبيق وهو مفتوح', 'UmrahScreen', 'samsung SM-N960U • Android 10', '2026.12.71', 1, at),
      ('e', 'Null check operator used on a null value', '', 'iPhone17,2 • iOS 26.5', '2026.12.65', 4, at),
      ('f', 'توقفت صفحة المحرر وحدها وبقي التطبيق', 'ChromaPage', 'iPhone17,2 • iOS 26.5', '2026.12.65', 1, at),
    ];
    final key = GlobalKey();
    Future<void> shot(String name, bool dark) async {
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    for (final dark in [false, true]) {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: const Directionality(textDirection: TextDirection.rtl, child: ErrsScreen())),
      ));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Null check operator used on a null value'), findsOneWidget);
      expect(find.text('تأخر الرسم'), findsNothing);
      await shot('errs_grave${dark ? '_dark' : ''}', dark);
      await t.tap(find.text('خفيف'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('تأخر الرسم'), findsNWidgets(2));
      expect(find.textContaining('أُصلحت كلها'), findsOneWidget);
      await shot('errs_light${dark ? '_dark' : ''}', dark);
    }
    final e = t.takeException();
    expect(e, isNull);
  });
}
