import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';
import 'package:smart_mushaf/ui/reader.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';

/// «أرقام الآيات» 1 2 3: the number read from the mark, the page as printed while it is off, the ring in the mark's
/// room while it is on (in the light page, the dark and «فضّي»), and its row in the settings.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the numbers of the ayahs as 1 2 3', (t) async {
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
      for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
        if (f.path.toLowerCase().contains('surah')) await _font('SurahNames', [f.path]);
      }
      await MushafLayout.I.ensureFont(2);
      await MushafLayout.I.ensureFont(572);
      await MushafLayout.I.ensureFont(1);
    });
    final st = AppSettings.I;

    final key = GlobalKey();
    Future<void> shot(String name, Widget child, {double h = 852}) async {
      t.view.physicalSize = Size(393, h) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ListenableBuilder(
          listenable: st,
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(st.theme == ReadTheme.night),
            home: Directionality(textDirection: TextDirection.rtl, child: child),
          ),
        ),
      ));
      await t.runAsync(() async {
        for (var f = 0; f < 5; f++) {
          await precacheImage(AssetImage('assets/faces/$f.webp'), key.currentContext!);
        }
        for (final n in ['frame/left', 'frame/mid', 'frame/crown', 'frame/right', 'surah_frame', 'surah_frame_night']) {
          await precacheImage(AssetImage('assets/images/$n.png'), key.currentContext!);
        }
      });
      for (var i = 0; i < 4; i++) {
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

    expect(endNumber('١٢'), 12);
    expect(endNumber('\u06DD٢٨٦'), 286);
    expect(endNumber('7'), 7);
    expect(endNumber('قل'), 0);
    expect(endNumber(''), 0);
    expect(st.plainNums, isFalse, reason: 'off until he turns it on');

    Widget page(int p, {int? sel}) => Material(child: MushafLinesPage(key: ValueKey('$p${st.face}${st.plainNums}'), page: p, selectedG: sel, headLink: true, onLongPress: (_) {}));
    // off: the page is the printed one, with no ring
    st.face = 0;
    await shot('nums_off', page(572));
    expect(find.byType(AyahRing), findsNothing);
    final ends = [for (final l in MushafLayout.I.pages[571]) for (final w in l.words) if (w.end) w].length;
    expect(ends, greaterThan(5));
    // the width of every line's words while it is off
    // (the plate at the page's foot is left out: its own digits change with the choice)
    Map<String, double> widths() => {
          for (final e in find.byType(GestureDetector).evaluate())
            if ((e.renderObject as RenderBox).localToGlobal(Offset.zero).dy < 790) '${e.renderObject!.paintBounds.size.width.toStringAsFixed(2)}@${(e.renderObject as RenderBox).localToGlobal(Offset.zero)}': 0
        };
    final before = widths().keys.toSet();
    st.setNum('ayahNums', 1);
    expect(st.plainNums, isTrue);
    final jinn = QuranData.I.pageAyahs[572];
    for (final (i, name) in [(0, 'day'), (3, 'night'), (4, 'silver')]) {
      st.face = i;
      await shot('nums_$name', page(572, sel: i == 0 ? null : jinn[1]));
      expect(find.byType(AyahRing), findsNWidgets(ends), reason: 'a ring for every mark, in $name');
      if (i == 0) expect(widths().keys.toSet(), before, reason: 'no word of the page moves when the rings come');
    }
    st.face = 0;
    await shot('nums_p2', page(2));
    // a page whose numbers have three digits
    await t.runAsync(() => MushafLayout.I.ensureFont(40));
    await shot('nums_p40', page(40));
    await t.runAsync(() => MushafLayout.I.ensureFont(48));
    await shot('nums_p48', page(48));

    // its row in the settings
    st.setNum('ayahNums', 0);
    await shot('nums_settings', Scaffold(body: ListView(children: const SettingsScreen().part(key.currentContext!, 'read'))), h: 900);
    expect(find.text('أرقام الآيات'), findsOneWidget);
    await t.tap(find.text('123'));
    await t.pump(const Duration(milliseconds: 300));
    expect(st.plainNums, isTrue);
    await t.tap(find.text('١٢٣'));
    await t.pump(const Duration(milliseconds: 300));
    expect(st.plainNums, isFalse);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
