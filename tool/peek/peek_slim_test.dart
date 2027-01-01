import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/tafsir.dart';
import 'package:smart_mushaf/services/day_store.dart';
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
  testWidgets('only al-Muyassar inside the app', (t) async {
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

    // the app as it is built now: only «الميسر» inside, the other seven read from the net or brought whole
    await t.runAsync(() => TafsirService.I.init());
    TafsirService.I.bundledIds = {'muyassar'};
    expect(TafsirService.I.byId('muyassar').bundled, isTrue);
    expect(TafsirService.I.byId('saadi').bundled, isFalse);
    for (final x in kTafsirs) {
      if (x.id != 'muyassar') expect(kTafsirMb[x.id], isNotNull, reason: 'the size of ${x.id} is said before it is brought');
    }
    // one who starts now reads the tafsir that is inside the app
    await t.runAsync(() => DayStore.I.load());
    expect(DayStore.I.tafsirId, 'muyassar');
    st.face = 0;
    await shot('slim_tafsirs_wait', const TafsirsScreen(), h: 1500);
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 200));
    }
    await shot('slim_tafsirs', const TafsirsScreen(), h: 1500);
    expect(find.textContaining('داخل التطبيق'), findsOneWidget, reason: 'one tafsir alone is inside');
    expect(find.textContaining('تنزيله 9 ميغا'), findsNWidgets(2));
    expect(find.textContaining('تنزيله 1.5 ميغا'), findsOneWidget);
    expect(find.text('أشهر التفاسير'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
