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

/// The five faces of the page (نهاري، أبيض، ورقي، ليلي، فضّي): what each stores, and a picture of a page in
/// each and of the small page under their buttons.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the faces of the page', (t) async {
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

    // what is stored: the four old faces exactly as they were, and the fifth a tone of the light page
    expect(st.face, 0);
    for (final (i, th, tone) in [(1, ReadTheme.day, 1), (2, ReadTheme.paper, 1), (3, ReadTheme.night, 1), (4, ReadTheme.day, 2), (3, ReadTheme.night, 2), (0, ReadTheme.day, 0)]) {
      st.face = i;
      expect((st.face, st.theme, st.numOf('dayTone', 0), st.silver), (i, th, tone, i == 4));
    }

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

    // FACES=1 takes the five small pictures anew (then: tool/faces.sh turns them into assets/faces)
    if (Platform.environment['FACES'] == '1') {
      AppFonts.surahNames = true;
      final ay = QuranData.I.pageAyahs[2];
      for (var i = 0; i < 5; i++) {
        st.face = i;
        await shot(
            'faces_$i',
            Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 390,
                height: 640,
                child: Builder(
                  builder: (c) => MediaQuery(
                    data: MediaQuery.of(c).copyWith(padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero),
                    child: Material(child: MushafLinesPage(key: ValueKey('f$i'), page: 2, still: true, selectedG: ay[1], onLongPress: (_) {})),
                  ),
                ),
              ),
            ));
      }
      st.face = 0;
    }

    Widget page(int p, {int? sel}) => Material(child: MushafLinesPage(key: ValueKey('$p${st.face}'), page: p, selectedG: sel, headLink: true, onLongPress: (_) {}));
    final jinn = QuranData.I.pageAyahs[572];
    for (var i = 0; i < 5; i++) {
      st.face = i;
      await shot('face_page_$i', page(572, sel: jinn[1]));
      // the panel over the page: a press on each button changes the small page
      await shot('face_wait', Material(child: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showReadingOptions(c), child: const Text('x'))))));
      await t.tap(find.text('x'));
      for (var k = 0; k < 4; k++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      expect(find.byType(FaceMini), findsNWidgets(5));
      final to = (i + 1) % 5;
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('peek/face_panel_$i.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      await t.tap(find.text(const ['نهاري', 'أبيض', 'ورقي', 'ليلي', 'فضّي'][to]).first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
      expect(st.face, to, reason: 'the button of face $to');
      t.takeException();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    }

    st.face = 4;
    await shot('face_settings', const SettingsScreen(), h: 1400);
    await t.tap(find.text('الألوان والخط'), warnIfMissed: false);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(FaceMini), findsNWidgets(4));
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('peek/face_settings_look.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
    for (final (n, f) in [('ورقي', 2), ('أبيض', 0), ('فضّي', 4)]) {
      await t.tap(find.text(n).first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
      expect(st.face, f, reason: n);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
