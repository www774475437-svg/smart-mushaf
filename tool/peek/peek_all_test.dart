// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide MaterialPageRoute;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/browse_data.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/main.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/page_route.dart';

import 'all_pages.dart';

/// Every page of the app opened inside the app itself: on a small phone, a common one, a tablet lying on its
/// side; light and dark; Arabic and English; and scrolled to its end. Whatever a page throws, or draws past
/// its own edges, is told with the page's name and the place in the code. What needs the phone itself
/// (Firebase, the player, the sensors) is not here and says so: that alone is passed over.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

const _pass = ['core/no-app', 'MissingPluginException', 'No Firebase App', 'HttpException', 'SocketException', 'statusCode: 400', 'HTTP request failed', 'LateInitializationError: Field \'_audioHandler'];

void main() {
  const only = String.fromEnvironment('ONLY');
  const shots = bool.fromEnvironment('SHOTS_ALL');
  const taps = bool.fromEnvironment('TAPS');
  const part = int.fromEnvironment('PART', defaultValue: -1);
  var pressed = 0, was = 0;
  const which = String.fromEnvironment('CASE');
  const cases = <(String, double, double, double, bool, String)>[
    ('small', 320, 568, 2, false, 'ar'),
    ('dark', 393, 852, 3, true, 'ar'),
    ('english', 360, 700, 3, false, 'en'),
    ('tablet', 1280, 800, 2, false, 'ar'),
  ];
  for (final cs in cases) {
    if (which.isNotEmpty && which != cs.$1) continue;
    testWidgets('every page: ${cs.$1}', (t) async {
      SharedPreferences.setMockInitialValues({'x_rvV2': 1, 'seenWelcome': true, 'lang': cs.$6, 'langSet': true});
      final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      bm.allMessagesHandler = (channel, handler, message) {
        if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
        if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
        return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
      };
      await t.runAsync(() async {
        await AppSettings.I.init();
        try {
          await UserStore.I.init();
        } catch (_) {}
        await QuranData.I.load();
        await MushafLayout.I.load();
        await AdhkarData.I.load();
        try {
          await Reciters.I.init();
        } catch (_) {}
        await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
        await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
        try {
          final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
          for (final p in cfg['packages'] as List) {
            if ((p as Map)['name'] == 'cupertino_icons') {
              await _font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
            }
          }
        } catch (_) {}
      });
      final st = AppSettings.I;
      st.lang = cs.$6;
      st.theme = cs.$5 ? ReadTheme.night : ReadTheme.day;
      t.view.physicalSize = Size(cs.$2, cs.$3) * cs.$4;
      t.view.devicePixelRatio = cs.$4;
      t.view.padding = FakeViewPadding(top: 40 * cs.$4, bottom: 24 * cs.$4);
      addTearDown(t.view.reset);

      final found = <String, Set<String>>{};
      var at = 'app';
      void note(String what, [StackTrace? s]) {
        if (_pass.any(what.contains)) return;
        final place = RegExp(r'(package:smart_mushaf/|lib/)([\w/]+\.dart:\d+)').allMatches('$what\n${s ?? ''}').map((m) => m.group(2)!).where((x) => !x.startsWith('main.dart')).take(3).join(' < ');
        final line = '${what.split('\n').where((l) => l.trim().isNotEmpty).take(2).join(' ').trim()}  @ $place';
        (found[line.length > 330 ? line.substring(0, 330) : line] ??= {}).add(at);
      }

      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        final all = d.toString();
        if (const bool.fromEnvironment('LOUD')) debugPrint('LOUD $at\n$all\n${d.stack.toString().split('\n').take(60).join('\n')}\nLOUDEND');
        final place = RegExp(r'/lib/[\w/]+\.dart:\d+').firstMatch(all)?.group(0) ?? '';
        note('${d.exceptionAsString()}\n ${place.replaceFirst('/lib/', 'lib/')}', d.stack);
        old?.call(d);
      };
      final key = GlobalKey();
      Future<void> rest(int n) async {
        for (var i = 0; i < n; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
          await t.pump(const Duration(milliseconds: 220));
        }
        t.takeException();
      }

      // what is built though it is far from sight: one child of a list taller than two and a half screens, with much in it
      final heavy = <String, int>{};
      void weigh(String who) {
        if (!const bool.fromEnvironment('WEIGH')) return;
        void look(Element e) {
          final r = e.renderObject;
          if (e is RenderObjectElement && r is RenderBox && r.hasSize && r.size.height > cs.$3 * 2.5 && (r.parentData is SliverMultiBoxAdaptorParentData || r.parent.runtimeType.toString() == '_RenderSingleChildViewport' || r.parent is RenderSliverToBoxAdapter)) {
            var n = 0;
            void c(Element x) {
              n++;
              x.visitChildren(c);
            }

            c(e);
            if (n > 1200) {
              String? where;
              e.visitAncestorElements((a) {
                final w = a.widget.runtimeType.toString();
                if (RegExp(r'(Screen|Sheet|Page|Tab|List|Card|Section|Body|View|Picker)$').hasMatch(w) && !w.startsWith('ListView') && !w.startsWith('Sliver')) {
                  where = w;
                  return false;
                }
                return true;
              });
              heavy['$who in $where ${r.size.height.round()}'] = n;
            }
          }
          e.visitChildren(look);
        }

        WidgetsBinding.instance.rootElement!.visitChildren(look);
      }

      rootTab.value = AppSettings.I.openMushaf ? kTabMushaf : kTabBrowse; // as main() does
      bindUmrahTab();
      await t.pumpWidget(RepaintBoundary(key: key, child: const SmartMushafApp()));
      await rest(4);
      final nav = BarRoutes.navKey.currentState;
      if (nav == null) debugPrint('ALL: no navigator');
      for (final p in allPages.entries) {
        if (only.isNotEmpty && !p.key.contains(only)) continue;
        if (part >= 0 && allPages.keys.toList().indexOf(p.key) % 4 != part) continue;
        at = p.key;
        try {
          nav!.push(MaterialPageRoute<void>(builder: (_) => p.key == 'durar.DurarScreen' ? Material(child: p.value()) : p.value()));
          final sw = Stopwatch()..start();
          await t.pump(const Duration(milliseconds: 16));
          final ms = sw.elapsedMilliseconds;
          await rest(4);
          if (const bool.fromEnvironment('WEIGH')) debugPrint('FIRST ${ms}ms ${p.key}');
          weigh(p.key);
          if (shots) {
            await t.runAsync(() async {
              final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
              final d = await img.toByteData(format: ui.ImageByteFormat.png);
              Directory('peek/all_${cs.$1}').createSync(recursive: true);
              File('peek/all_${cs.$1}/${p.key}.png').writeAsBytesSync(d!.buffer.asUint8List());
            });
          }
          if (taps) {
            // every button of the page pressed, one after another, the page opened anew for each
            for (var i = 0; i < 45; i++) {
              final all = find.byWidgetPredicate((w) => (w is InkResponse && w.onTap != null) || (w is GestureDetector && w.onTap != null) || (w is ButtonStyleButton && w.onPressed != null) || (w is Switch && w.onChanged != null)).hitTestable();
              final n = all.evaluate().length;
              if (i >= n) break;
              at = '${p.key}#$i';
              final box = t.renderObject(all.at(i));
              // the bar at the foot is the same on every page
              if (box is RenderBox && box.hasSize && box.localToGlobal(Offset.zero).dy < cs.$3 - 125) {
                await t.tapAt(box.localToGlobal(box.size.center(Offset.zero)));
                await rest(3);
                weigh(at);
                pressed++;
              }
              if (box is! RenderBox || !box.hasSize || pressed == was) continue;
              was = pressed;
              nav.popUntil((r) => r.isFirst);
              await rest(1);
              nav.push(MaterialPageRoute<void>(builder: (_) => Material(child: p.value())));
              await rest(2);
            }
            debugPrint('DONE ${p.key} $pressed');
            nav.popUntil((r) => r.isFirst);
            await rest(2);
            continue;
          }
          // down to the end, and back
          for (final s in t.stateList<ScrollableState>(find.byType(Scrollable)).toList()) {
            if (!s.mounted || s.position.axis != Axis.vertical || !s.position.hasContentDimensions) continue;
            final view = s.position.viewportDimension;
            for (var i = 0; i < 10 && s.mounted && s.position.pixels < s.position.maxScrollExtent - 1; i++) {
              s.position.jumpTo((s.position.pixels + view * 0.8).clamp(0, s.position.maxScrollExtent).toDouble());
              await t.pump(const Duration(milliseconds: 60));
            }
          }
          await rest(1);
        } catch (e, s) {
          note('OPEN $e', s);
        }
        try {
          nav!.popUntil((r) => r.isFirst);
          await rest(3);
        } catch (e, s) {
          note('LEAVE $e', s);
        }
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 11));
      final e = t.takeException();
      if (e != null) note('END $e');
      FlutterError.onError = old;
      for (final f in found.entries) {
        debugPrint('ALL ${cs.$1} | ${f.value.length} | ${f.value.take(4).join(',')} | ${f.key}');
      }
      for (final h in (heavy.entries.toList()..sort((a, b) => b.value - a.value)).take(60)) {
        debugPrint('HEAVY ${h.value} ${h.key}');
      }
      debugPrint('ALL ${cs.$1}: ${allPages.length} pages, $pressed presses, ${found.length} notes');
    }, timeout: const Timeout(Duration(minutes: 40)));
  }
}
