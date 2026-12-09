// A tour of the app that plays by itself (--dart-define=DEMO=1), for the store pictures and the store video.
// It touches the screen the way a finger does: real touches at real places, so every page behaves as it does for a person.
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'services/prayer_ctl.dart';
import 'services/settings.dart';
import 'ui/common.dart';

class Demo {
  static const bool on = String.fromEnvironment('DEMO') == '1';

  /// Where the finger is now (null: lifted); drawn as a soft dot over the app.
  static final finger = ValueNotifier<Offset?>(null);
  static int _ptr = 500;
  static final _t0 = DateTime.now();
  static Duration get _ts => DateTime.now().difference(_t0);

  static Size get size {
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    return v.physicalSize / v.devicePixelRatio;
  }

  static Offset at(double fx, double fy) => Offset(size.width * fx, size.height * fy);
  static Future<void> wait(int ms) => Future.delayed(Duration(milliseconds: ms));
  static void _send(PointerEvent e) => GestureBinding.instance.handlePointerEvent(e);

  /// Tells the outside which picture to take now, and holds still while it is taken.
  /// Set by the app: takes the picture of the whole app as it is now.
  static Future<void> Function(String name)? shoot;

  static Future<void> mark(String name) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      File('${dir.path}/demo_step.txt').writeAsStringSync(name);
    } catch (_) {}
    if (shoot != null && name != 'end') await shoot!(name);
    // ignore: avoid_print
    print('DEMO $name');
    await wait(1900);
  }

  static Future<void> tapAt(Offset p, {int hold = 80}) async {
    final id = _ptr++;
    finger.value = p;
    await wait(220);
    _send(PointerDownEvent(pointer: id, position: p, timeStamp: _ts));
    await wait(hold);
    _send(PointerUpEvent(pointer: id, position: p, timeStamp: _ts));
    await wait(200);
    finger.value = null;
  }

  static Future<void> longPress(Offset p) => tapAt(p, hold: 950);

  /// A drag from [a] to [b], easing in and out along a slight arc like a thumb.
  static Future<void> swipe(Offset a, Offset b, {int ms = 380, bool fling = false}) async {
    final id = _ptr++;
    finger.value = a;
    await wait(170);
    _send(PointerDownEvent(pointer: id, position: a, timeStamp: _ts));
    var prev = a;
    final n = (ms / 16).round();
    final d = b - a;
    final len = d.distance == 0 ? 1.0 : d.distance;
    final side = Offset(-d.dy / len, d.dx / len);
    for (var i = 1; i <= n; i++) {
      final t = i / n;
      final e = fling ? Curves.easeIn.transform(t) : Curves.easeInOut.transform(t);
      final p = Offset.lerp(a, b, e)! + side * (math.sin(math.pi * t) * 10);
      _send(PointerMoveEvent(pointer: id, position: p, delta: p - prev, timeStamp: _ts));
      finger.value = p;
      prev = p;
      await wait(16);
    }
    _send(PointerUpEvent(pointer: id, position: prev, timeStamp: _ts));
    await wait(120);
    finger.value = null;
  }

  /// The middle of a text now on the screen and able to be touched; null when it is not there.
  static Offset? findText(String s, {bool contains = false}) {
    Offset? hit;
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    void visit(Element e) {
      final w = e.widget;
      String? t;
      if (w is Text) {
        t = w.data ?? w.textSpan?.toPlainText();
      } else if (w is RichText) {
        t = w.text.toPlainText();
      }
      if (t != null && (contains ? t.contains(s) : t.trim() == s)) {
        final r = e.renderObject;
        if (r is RenderBox && r.attached && r.hasSize) {
          final c = r.localToGlobal(r.size.center(Offset.zero));
          if (c.dx > 0 && c.dy > 0 && c.dx < size.width && c.dy < size.height) {
            final res = HitTestResult();
            GestureBinding.instance.hitTestInView(res, c, view.viewId);
            if (res.path.any((x) => x.target == r)) hit = c;
          }
        }
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return hit;
  }

  static Future<bool> tapText(String s, {bool contains = false}) async {
    final p = findText(s, contains: contains);
    // ignore: avoid_print
    print('DEMO tap "$s" ${p == null ? 'NOT FOUND' : 'at ${p.dx.round()},${p.dy.round()}'}');
    if (p == null) return false;
    await tapAt(p);
    return true;
  }

  static Future<void> back() async {
    await BarRoutes.navKey.currentState?.maybePop();
    await wait(700);
  }

  static Future<void> scrollDown({int ms = 650, double from = 0.72, double to = 0.30}) => swipe(at(0.5, from), at(0.52, to), ms: ms);
  static Future<void> scrollUp({int ms = 650}) => swipe(at(0.5, 0.30), at(0.52, 0.72), ms: ms);

  /// The next page of the mushaf: the page is pulled from left to right, as an Arabic book turns.
  static Future<void> nextPage() => swipe(at(0.18, 0.52), at(0.86, 0.50), ms: 420);

  /// The whole tour. [show] moves between the bottom sections when a touch on their names does not find them.
  static Future<void> run(void Function(int tab) show) async {
    Future<void> tab(String name, int i) async {
      if (!await tapText(name)) show(i);
      await wait(2600);
    }

    // a place for the prayer times (Makkah), as a user who allowed his location
    try {
      PrayerCtl.I.setPlace(21.4225, 39.8262, 'مكة المكرمة');
    } catch (_) {}
    await wait(9000);
    await mark('01_mushaf_first');
    await nextPage();
    await wait(1300);
    await nextPage();
    await wait(1700);
    await mark('02_mushaf_page');
    await nextPage();
    await wait(1500);
    await longPress(at(0.5, 0.33));
    await wait(1800);
    await mark('03_ayah');
    await scrollDown(ms: 600, from: 0.80, to: 0.45);
    await wait(900);
    await mark('04_ayah_more');
    await back();
    await tapAt(at(0.5, 0.55));
    await wait(900);
    await mark('05_mushaf_bars');

    await tab('تصفح', kTabBrowse);
    await mark('06_browse');
    await scrollDown();
    await wait(900);
    await mark('07_browse_2');
    await scrollDown();
    await wait(900);
    await mark('08_browse_3');
    await scrollUp();
    await scrollUp();
    await wait(700);
    if (await tapText('الأذكار')) {
      await wait(2400);
      await mark('09_adhkar');
      if (await tapText('أذكار الصباح', contains: true)) {
        await wait(2200);
        await mark('10_adhkar_page');
        await back();
      }
      await back();
    }
    if (await tapText('أوقات الصلاة', contains: true)) {
      await wait(3000);
      await mark('11_prayer');
      await back();
    }
    await scrollDown();
    await wait(600);
    if (await tapText('التسميع')) {
      await wait(2600);
      await mark('12_tasmee');
      await back();
    }
    await scrollUp();

    await tab('استمع', kTabListen);
    await mark('13_listen');
    await scrollDown();
    await wait(900);
    await mark('14_listen_2');
    await scrollUp();

    await tab('المكتبة', kTabLibrary);
    await mark('15_library');
    await scrollDown();
    await wait(900);
    await mark('16_library_2');
    await scrollUp();

    AppSettings.I.theme = ReadTheme.night;
    await wait(600);
    await tab('المصحف', kTabMushaf);
    await wait(1200);
    await mark('17_night');
    await nextPage();
    await wait(1600);
    await mark('18_night_2');
    await tab('تصفح', kTabBrowse);
    await mark('19_night_browse');
    AppSettings.I.theme = ReadTheme.day;
    await wait(800);
    await mark('end');
  }
}

/// The finger's dot over the app while the tour plays.
class DemoFinger extends StatelessWidget {
  final Widget child;
  const DemoFinger({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(
        textDirection: TextDirection.ltr,
        children: [
          child,
          ValueListenableBuilder<Offset?>(
            valueListenable: Demo.finger,
            builder: (_, p, __) => p == null
                ? const SizedBox.shrink()
                : Positioned(
                    left: p.dx - 22,
                    top: p.dy - 22,
                    child: IgnorePointer(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0x55FFFFFF),
                          border: Border.all(color: const Color(0x99777777), width: 1.5),
                          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8)],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      );
}
