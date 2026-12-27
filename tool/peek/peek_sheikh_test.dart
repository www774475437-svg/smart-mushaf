import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/ui/readers_dev.dart';
import 'package:smart_mushaf/ui/about_screen.dart';
import 'package:smart_mushaf/ui/reader.dart';
import 'package:smart_mushaf/data/browse_data.dart';
import 'package:smart_mushaf/services/prayer_ctl.dart';
import 'package:smart_mushaf/ui/adhkar.dart';
import 'package:smart_mushaf/ui/prayer_screen.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/ask.dart';
import 'package:smart_mushaf/services/majlis_cloud.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/majlis_sheikhs.dart';
import 'package:smart_mushaf/services/lesson_cloud.dart';
import 'package:smart_mushaf/ui/ask.dart';
import 'package:smart_mushaf/ui/majlis.dart' show askSure;
import 'package:smart_mushaf/ui/mukhtasar_audio.dart';
import 'package:smart_mushaf/ui/reciter_sheet.dart';
import 'package:smart_mushaf/ui/majlis_book.dart';
import 'package:smart_mushaf/ui/promo_dev.dart';
import 'package:smart_mushaf/ui/umrah.dart';
import 'package:smart_mushaf/ui/site_gate.dart';
import 'package:smart_mushaf/ui/listen_way.dart';
import 'package:smart_mushaf/ui/library.dart';
import 'package:smart_mushaf/services/durar_store.dart';
import 'package:smart_mushaf/ui/search.dart';
import 'package:smart_mushaf/ui/qibla.dart';
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/services/umrah_pts.dart';
import 'package:smart_mushaf/ui/majlis_family.dart';
import 'package:smart_mushaf/ui/majlis_intro.dart';
import 'package:smart_mushaf/ui/majlis_lesson.dart';
import 'package:smart_mushaf/ui/majlis_live.dart';
import 'package:smart_mushaf/ui/stats.dart';
import 'package:smart_mushaf/ui/tasmee.dart';
import 'package:smart_mushaf/ui/weekly_goals.dart';

/// Draws the booking sheet (the circle, and a time alone) and the sheikh's bookings page, with example
/// bookings, to be looked at before they go out.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('booking at a sheikh', (t) async {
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
        await _font('Scheherazade', ['assets/fonts/Scheherazade-Regular.ttf']);
      } catch (_) {}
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
    await t.runAsync(() async {
      await QuranData.I.load();
      await MushafLayout.I.load();
      try {
        await MushafLayout.I.ensureFont(1);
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

    const s = Sheikh('demoBook', {
      'name': 'الشيخ ياسر السدي',
      'branch': 0,
      'cap': 30,
      'used': 0,
      'demo': true,
      'riwaya': 'حفص عن عاصم',
      'bio': 'مثال للعرض فقط: هكذا تظهر صفحة الشيخ ونبذته ومواعيد حلقته حين ينضمّ إلى المقرأة.',
      'times': ['السبت والاثنين والأربعاء بعد العشاء', 'الجمعة بعد الفجر'],
    });
    for (final d in [false, true]) {
      await open(Scaffold(appBar: GlassAppBar(title: const Text('الشيخ')), body: const SheikhPage(s: s)), dark: d);
      await save('sheikh${d ? '_dark' : ''}');
    }
  });
}
