// Looks at the light way of a weak phone beside the frosted one, and at the word of a new version.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/services/lite.dart';
import 'package:smart_mushaf/services/new_ver.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/new_ver.dart';

Future<void> _fonts() async {
  final l = FontLoader('Tajawal');
  for (final f in ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
  final m = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(File('${Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/sdk/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync().buffer)));
  try {
    await m.load();
  } catch (_) {}
}

void main() {
  test('newer', () {
    expect(NewVer.newer('2026.12.63', '2026.12.59'), isTrue);
    expect(NewVer.newer('2026.12.59', '2026.12.59'), isFalse);
    expect(NewVer.newer('2026.12.59', '2026.12.63'), isFalse);
    expect(NewVer.newer('2027.1.2', '2026.12.63'), isTrue);
    expect(NewVer.newer('', '2026.12.63'), isFalse);
    expect(NewVer.newer('2026.12.63', ''), isFalse);
    expect(NewVer.newer('1.0.33', '1.0.32'), isTrue);
  });

  for (final lite in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets('glass lite=$lite dark=$dark', (t) async {
        SharedPreferences.setMockInitialValues({});
        final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        bm.allMessagesHandler = (channel, handler, message) {
          if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
          return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
        };
        await t.runAsync(() async {
          await AppSettings.I.init();
          await _fonts();
        });
        t.view.physicalSize = const Size(1179, 1500);
        t.view.devicePixelRatio = 3;
        Lite.on.value = lite;
        NewVer.has.value = true;
        final key = GlobalKey();
        await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light, fontFamily: 'Tajawal', useMaterial3: true),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                backgroundColor: dark ? const Color(0xFF0E0E10) : const Color(0xFFF2F2F7),
                body: Stack(children: [
                  // something under the glass, so its frost (or its plain face) can be told
                  Positioned.fill(
                    child: Column(children: [
                      const SizedBox(height: 70),
                      for (var i = 0; i < 9; i++)
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ ' * 2, maxLines: 1, style: TextStyle(fontSize: 22, color: dark ? Colors.white : Colors.black)),
                        ),
                    ]),
                  ),
                  Positioned(
                    top: 50,
                    left: 16,
                    right: 16,
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Glass(radius: 24, child: const SizedBox(width: 150, height: 48, child: Center(child: Text('أزرار')))),
                      Glass(radius: 24, near: true, child: const SizedBox(width: 110, height: 48, child: Center(child: Text('بحث')))),
                    ]),
                  ),
                  Positioned(top: 150, left: 40, right: 40, child: SoftButton(label: 'زر أساسي', onTap: () {})),
                  Positioned(top: 220, left: 40, right: 40, child: SoftButton(label: 'زر ثانٍ', soft: true, onTap: () {})),
                  const Positioned(top: 300, left: 0, right: 0, child: UpdateCard()),
                  Positioned(
                    bottom: 20,
                    left: 12,
                    right: 12,
                    child: Glass(radius: 34, child: const SizedBox(height: 70, child: Center(child: Text('الشريط السفلي')))),
                  ),
                ]),
              ),
            ),
          ),
        ));
        await t.pump(const Duration(milliseconds: 400));
        expect(tester_noError(t), isTrue);
        await t.runAsync(() async {
          final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1.5);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/lite_${lite ? 'on' : 'off'}_${dark ? 'dark' : 'light'}.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
        Lite.on.value = false;
        NewVer.has.value = false;
      });
    }
  }

  testWidgets('glass turns light while open and keeps what is in it', (t) async {
    Lite.on.value = false;
    final c = TextEditingController(text: 'باقٍ');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: Glass(child: SizedBox(width: 200, height: 60, child: TextField(controller: c)))))));
    final before = t.state(find.byType(EditableText));
    Lite.on.value = true;
    await t.pump();
    expect(identical(before, t.state(find.byType(EditableText))), isTrue);
    expect(t.takeException(), isNull);
    Lite.on.value = false;
  });
}

bool tester_noError(WidgetTester t) => t.takeException() == null;
