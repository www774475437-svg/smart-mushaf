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
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_ayah.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';
import 'package:smart_mushaf/ui/reader.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';
import 'package:smart_mushaf/ui/tasmee.dart';

/// A page (or an ayah) whose own letters are still being opened is never written in other letters:
/// it waits, and then comes as it is printed. Where its letters cannot be had, it is written plainly.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void _none(int g) {}

int _texts(WidgetTester t, bool Function(String f) fam) {
  var n = 0;
  for (final e in t.allWidgets) {
    if (e is! RichText) continue;
    // every piece of writing on the screen ends as a RichText: its own style and those inside it
    e.text.visitChildren((sp) {
      final f = sp.style?.fontFamily;
      if (f != null && fam(f) && sp is TextSpan && (sp.text ?? '').trim().isNotEmpty) n++;
      return true;
    });
  }
  return n;
}

void main() {
  testWidgets('the mushaf on a tablet, upright and on its side', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.startsWith('dev.flutter.pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await AppFonts.init();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
    });
    final lay = MushafLayout.I;
    final key = GlobalKey();
    Future<void> open(Widget page, Size size) async {
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          home: Directionality(textDirection: TextDirection.rtl, child: page),
        ),
      ));
      await t.pump(const Duration(milliseconds: 30));
    }

    Future<void> save(String name) async {
      final e = t.takeException();
      if (e != null) debugPrint('PEEK $name: ${e.toString().split('\n').take(6).join(' | ')}');
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    Future<void> ready(List<int> pages) async {
      await t.runAsync(() async {
        for (var i = 0; i < 60 && !pages.every(lay.fontReady); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      });
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    // the recitation page: the mushaf's own page; its bars go down once he recites, and a touch at the
    // foot of the screen brings them back
    const phone = Size(393, 852);
    await open(const TasmeeScreen(page: 300), phone);
    await ready([300]);
    await save('tas_before');
    TasmeeScreen.peekOn = true;
    await open(const TasmeeScreen(page: 300), phone);
    await ready([300]);
    await t.pump(const Duration(milliseconds: 500));
    await save('tas_on_bars');
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 600));
    await save('tas_on_bare');
    await t.tapAt(const Offset(196, 830));
    await t.pump(const Duration(milliseconds: 600));
    await save('tas_on_back');
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 600));
    await save('tas_on_bare2');
    AppSettings.I.setNum('zoom', 150);
    await open(const TasmeeScreen(page: 300), phone);
    await ready([300]);
    await t.pump(const Duration(seconds: 6));
    await save('tas_zoom');
    AppSettings.I.setNum('zoom', 100);
    await open(const TasmeeScreen(page: 300), const Size(820, 1180));
    await ready([300]);
    await save('tas_ipad');
    TasmeeScreen.peekOn = false;
    await open(const SizedBox.shrink(), phone);
    await t.pump(const Duration(seconds: 8));

    // the tafsir's letter and size in the settings, and the tafsir written in them
    await _font('NotoNaskh', ['assets/fonts/NotoNaskh-Regular.ttf']);
    await open(const SettingsPartScreen(title: 'الألوان والخط', keys: ['look']), const Size(393, 852));
    await t.pump(const Duration(milliseconds: 400));
    await t.drag(find.byType(ListView).first, const Offset(0, -600));
    await t.pump(const Duration(milliseconds: 400));
    await save('tafsir_font_settings');
    AppSettings.I.tafsirFont = 'NotoNaskh';
    AppSettings.I.bookFont = 22;
    await t.pump(const Duration(milliseconds: 400));
    await save('tafsir_font_settings_naskh');
    AppSettings.I.tafsirFont = 'Tajawal';
    AppSettings.I.bookFont = 17;
    // a page of lists on a tablet lying on its side: a comfortable width in the middle
    await open(const Wide(child: SettingsPartScreen(title: 'الألوان والخط', keys: ['look'])), const Size(1180, 820));
    await t.pump(const Duration(milliseconds: 400));
    await save('tablet_settings_side');

    for (final (name, size) in const [('ipad_up', Size(820, 1180)), ('ipad_side', Size(1180, 820)), ('tab_up', Size(800, 1280)), ('tab_side', Size(1280, 800)), ('mini_side', Size(1133, 744))]) {
      await open(const MushafScreen(page: 300, embedded: true), size);
      await ready([299, 300, 301]);
      await save('tablet_$name');
      // the bars leave the page to itself after their rest
      await t.pump(const Duration(seconds: 6));
      await t.pump(const Duration(milliseconds: 400));
      await save('tablet_${name}_bare');
      await open(const SizedBox.shrink(), size);
      await t.pump(const Duration(seconds: 2));
    }
  });
}
