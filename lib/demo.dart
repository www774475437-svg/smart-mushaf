// A tour of the app that plays by itself (--dart-define=DEMO=1), for the store pictures and the store video.
// It touches the screen the way a finger does: real touches at real places, so every page behaves as it does for a person.
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'data/book_marks.dart';
import 'data/browse_data.dart';
import 'data/kutub.dart';
import 'services/audio.dart';
import 'services/prayer_ctl.dart';
import 'services/settings.dart';
import 'ui/about_screen.dart';
import 'ui/account.dart';
import 'ui/asma.dart';
import 'ui/ayah_day.dart';
import 'ui/ayah_sheet.dart';
import 'ui/durar.dart';
import 'ui/hifz_extras.dart';
import 'ui/hifz_plan.dart';
import 'ui/index_screen.dart';
import 'ui/khatma.dart';
import 'ui/memorize.dart';
import 'ui/notifications_screen.dart';
import 'ui/quran_counts.dart';
import 'ui/reciters_screen.dart';
import 'ui/report.dart';
import 'ui/settings_screen.dart';
import 'ui/smart_tafsir.dart';
import 'ui/stats.dart';
import 'ui/tasmee_modes.dart';
import 'ui/tests_hub.dart';
import 'ui/tools.dart';
import 'ui/adhkar.dart';
import 'ui/book_saved.dart';
import 'ui/fiqh_book.dart';
import 'ui/kutub.dart';
import 'ui/common.dart';
import 'ui/hifz_method.dart';
import 'ui/prayer_screen.dart';
import 'ui/search.dart';
import 'ui/tasmee.dart';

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

  /// The words shown over the app for the part of the tour now playing (null: none).
  static final caption = ValueNotifier<String?>(null);

  /// Shows [text] over the app and notes the moment, so the film can be cut at each part.
  static Future<void> cap(String? text) async {
    caption.value = text;
    try {
      final dir = await getApplicationDocumentsDirectory();
      File('${dir.path}/demo_caps.txt')
          .writeAsStringSync('${DateTime.now().millisecondsSinceEpoch}|${text ?? '-'}\n', mode: FileMode.append);
    } catch (_) {}
  }

  static Future<void> open(Widget w) async {
    BarRoutes.navKey.currentState?.push(MaterialPageRoute(builder: (_) => w));
    await wait(900);
  }

  /// Types [s] letter by letter into the text box now on the screen, as a keyboard would.
  static Future<void> type(String s) async {
    EditableTextState? box;
    void visit(Element e) {
      if (e is StatefulElement && e.state is EditableTextState) box ??= e.state as EditableTextState;
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    if (box == null) return;
    for (var i = 1; i <= s.length; i++) {
      final t = s.substring(0, i);
      box!.userUpdateTextEditingValue(
          TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length)), SelectionChangedCause.keyboard);
      await wait(170);
    }
  }

  /// One part of the tour: its words over the app, then its touches. A part that goes wrong or
  /// takes too long is left, and the tour goes on with the next one.
  static Future<void> _step(String? title, Future<void> Function() body, {bool clean = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (clean) {
      // a new part starts from the main sections, with nothing left open over them
      BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
      await wait(500);
    }
    await cap(title);
    try {
      await body().timeout(const Duration(seconds: 25));
    } catch (e) {
      // ignore: avoid_print
      print('DEMO step "$title" failed: $e');
    }
  }

  /// A look at the library's reader, for checking it by eye (PART=look): each `mark` is a picture.
  static Future<void> _look() async {
    Future<void> go(String name, Future<void> Function() f) async {
      try {
        await f().timeout(const Duration(seconds: 60));
      } catch (e) {
        // ignore: avoid_print
        print('DEMO look "$name" failed: $e');
      }
      await mark(name);
    }

    await BookMarks.I.load();
    await FiqhBook.I.load();
    const pg = 120;
    final leaf = FiqhBook.I.pages[pg];
    final para = leaf.paras.indexWhere((p) => !p.startsWith('\u0001') && p.length > 120);
    if (para >= 0) {
      final t = leaf.paras[para];
      BookMarks.I.colour('fiqh', 'فقه الأدعية والأذكار', pg, 'ج${leaf.vol} ص${leaf.no}', para, 12, 70, t.substring(12, 70), 0);
      BookMarks.I.colour('fiqh', 'فقه الأدعية والأذكار', pg, 'ج${leaf.vol} ص${leaf.no}', para, 90, 118, t.substring(90, 118), 2);
      BookMarks.I.quote('fiqh', 'فقه الأدعية والأذكار', pg, 'ج${leaf.vol} ص${leaf.no}', t.substring(0, math.min(160, t.length)));
    }
    await go('r1_book', () async {
      await open(const FiqhPageScreen(start: pg));
      await wait(1500);
    });
    await go('r2_selected', () async {
      await longPress(at(0.5, 0.42));
      await wait(900);
    });
    await go('r3_scroll', () async {
      await tapAt(at(0.5, 0.2));
      await wait(400);
      await tapText('نص متصل');
      await wait(1200);
      await scrollDown(ms: 700);
      await wait(900);
    });
    await go('r4_menu', () async {
      await tapText('كالكتاب');
      await wait(900);
      // the three lines: the last button of the top bar (at the left in an Arabic page)
      await tapAt(Offset(26, MediaQueryData.fromView(WidgetsBinding.instance.platformDispatcher.views.first).padding.top + 28));
      await wait(1100);
    });
    await go('r5_index', () async {
      await tapText('الفهرس');
      await wait(1200);
    });
    await go('r6_search', () async {
      await back();
      await tapAt(Offset(26, MediaQueryData.fromView(WidgetsBinding.instance.platformDispatcher.views.first).padding.top + 28));
      await wait(900);
      await tapText('بحث في الكتاب');
      await wait(900);
      await type('الدعاء');
      await wait(2500);
    });
    await go('r7_saved', () async {
      FocusManager.instance.primaryFocus?.unfocus();
      BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
      await wait(600);
      await open(BookSavedScreen(onOpen: (_) {}));
      await wait(1200);
    });
    await go('r8_quotes', () async {
      await tapText('الاقتباسات', contains: true);
      await wait(900);
    });
    // a downloaded book that has a printed copy: the switch with its three ways
    await go('r9_kitab', () async {
      BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
      await Kutub.I.load();
      final b = Kutub.I.list.firstWhere((x) => x.pdf.isNotEmpty, orElse: () => Kutub.I.list.first);
      if (!Kutub.I.have.contains(b.id)) await Kutub.I.download(b);
      final k = await Kutub.I.open(b.id);
      await open(KitabPageScreen(id: b.id, book: k!, start: math.min(30, k.pages.length - 1)));
      await wait(1500);
    });
    await go('r10_pdf', () async {
      await tapText('مصوّر PDF');
      await wait(18000);
    });
    await go('r11_night', () async {
      await tapText('كالكتاب');
      AppSettings.I.theme = ReadTheme.night;
      await wait(1500);
    });
    AppSettings.I.theme = ReadTheme.day;
  }


  /// Every page of the app, one picture each, to judge its colours and shapes by eye (LOOK=2).
  static Future<void> _style(void Function(int tab) show) async {
    Future<void> pic(String name, Widget Function() w, {bool down = false}) async {
      try {
        BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
        await wait(400);
        await open(w());
        await wait(1600);
      } catch (e) {
        // ignore: avoid_print
        print('DEMO style "$name" failed: $e');
      }
      await mark(name);
      if (down) {
        try {
          await scrollDown(ms: 700);
          await wait(900);
        } catch (_) {}
        await mark('${name}_b');
      }
    }

    for (final (n, t) in [('a1_browse', kTabBrowse), ('a2_listen', kTabListen), ('a3_library', kTabLibrary), ('a4_more', kTabSettings), ('a5_mushaf', kTabMushaf)]) {
      show(t);
      await wait(1800);
      await mark(n);
      if (t != kTabMushaf) {
        try {
          await scrollDown(ms: 700);
          await wait(900);
        } catch (_) {}
        await mark('${n}_b');
      }
    }
    try {
      final c = BarRoutes.navKey.currentContext;
      if (c != null) {
        // ignore: use_build_context_synchronously
        showAyahSheet(c, 9);
        await wait(1800);
      }
    } catch (_) {}
    await mark('a6_ayah_sheet');
    await back();
    show(kTabBrowse);
    await pic('b1_settings', () => const SettingsScreen(), down: true);
    await pic('b2_account', () => const AccountScreen());
    await pic('b3_notifications', () => const NotificationsScreen());
    await pic('b4_about', () => const AboutScreen());
    await pic('c1_khatma', () => const KhatmaScreen());
    await pic('c2_stats', () => const StatsScreen(), down: true);
    await pic('c3_report', () => const WeeklyReportScreen());
    await pic('c4_ayah_day', () => const AyahDayScreen());
    await pic('c5_asma', () => const AsmaScreen());
    await pic('c6_hijri', () => const HijriScreen());
    await pic('c7_prayer', () => const PrayerScreen(), down: true);
    await pic('c8_adhkar', () => const AdhkarScreen());
    await pic('c9_counts', () => const QuranCountsScreen());
    await pic('d1_tasmee', () => const TasmeeScreen(page: 3));
    await pic('d2_tasmee_modes', () => const TasmeeModesScreen());
    await pic('d3_tests', () => const TestsScreen());
    await pic('d4_memorize', () => const MemorizeScreen());
    await pic('d5_hifz_plan', () => const HifzPlanScreen());
    await pic('d6_hifz_method', () => const HifzMethodScreen());
    await pic('d7_achievements', () => const AchievementsScreen());
    await pic('e1_index', () => const IndexScreen());
    await pic('e2_search', () => const SearchScreen());
    await pic('e3_reciters', () => const RecitersScreen());
    await pic('e4_smart_tafsir', () => const SmartTafsirScreen());
    await pic('e5_durar', () => const DurarScreen());
    await pic('e6_zakat', () => const ZakatScreen());
    // the same main pages at night
    AppSettings.I.theme = ReadTheme.night;
    await wait(800);
    BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
    show(kTabBrowse);
    await wait(1500);
    await mark('n1_browse');
    await pic('n2_settings', () => const SettingsScreen());
    await pic('n3_khatma', () => const KhatmaScreen());
    await pic('n4_tasmee', () => const TasmeeScreen(page: 3));
    AppSettings.I.theme = ReadTheme.day;
  }

  /// The whole tour, in three parts of about half a minute each (one store film per part).
  /// [show] moves between the bottom sections when a touch on their names does not find them.
  static Future<void> run(void Function(int tab) show) async {
    Future<void> tab(String name, int i) async {
      if (!await tapText(name)) show(i);
      await wait(1400);
    }

    // a place for the prayer times (Makkah), as a user who allowed his location
    try {
      PrayerCtl.I.setPlace(21.4225, 39.8262, 'مكة المكرمة');
    } catch (_) {}
    show(kTabMushaf);
    await wait(9000);

    // which part to play (the simulator gives PART=1/2/3 for one short film each; none: all)
    final part = Platform.environment['PART'] ?? '';
    if (const String.fromEnvironment('LOOK') == '2') {
      await _style(show);
      await mark('end');
      return;
    }
    if (const String.fromEnvironment('LOOK') == '1') {
      await _look();
      await mark('end');
      return;
    }
    if (part.isEmpty || part == '1') {
      // ---------- part 1: the mushaf
      await _step('مصحف المدينة بخط واضح', () async {
        await wait(1500);
        await nextPage();
        await wait(1300);
        await nextPage();
        await wait(1500);
      });
      await _step('تقليب عمودي سلس', () async {
        AppSettings.I.scrollMode = true;
        await wait(1000);
        await scrollDown(ms: 1000, from: 0.75, to: 0.35);
        await wait(500);
        await scrollDown(ms: 1000, from: 0.75, to: 0.35);
        await wait(900);
        AppSettings.I.scrollMode = false;
        await wait(900);
      });
      await _step('اضغط على الآية: التفسير والتلاوة', () async {
        await longPress(at(0.5, 0.33));
        await wait(1600);
        await scrollDown(ms: 700, from: 0.80, to: 0.50);
        await wait(1300);
      });
      await _step('تلاوة تتابعها الآيات', () async {
        if (!await tapText('تشغيل')) await back();
        await wait(1200);
        if (findText('التلاوة') != null) await back();
        await wait(6500);
      });
      await _step('البحث في القرآن', () async {
        try {
          await AudioCtl.I.stop();
        } catch (_) {}
        await open(const SearchScreen());
        FocusManager.instance.primaryFocus?.unfocus();
        await wait(300);
        await type('الصابرين');
        FocusManager.instance.primaryFocus?.unfocus();
        await wait(2200);
        await tapAt(at(0.5, 0.30));
        await wait(2200);
      }, clean: true);
    }
    if (part.isEmpty || part == '2') {
      // ---------- part 2: the day, remembrance, prayer and memorizing
      await _step('تصفّح: يومك في صفحة واحدة', () async {
        await tab('تصفح', kTabBrowse);
        await scrollDown(ms: 900);
        await wait(900);
        await scrollUp(ms: 800);
        await wait(500);
      }, clean: true);
      await _step('أذكار الصباح والمساء بعدّاد', () async {
        if (!await tapText('الأذكار')) await open(const AdhkarScreen());
        await wait(1500);
        if (await tapText('أذكار الصباح', contains: true)) {
          await wait(1500);
          for (var i = 0; i < 3; i++) {
            await tapAt(at(0.5, 0.36));
            await wait(350);
          }
          await wait(900);
          await back();
        }
        await back();
      }, clean: true);
      await _step('أوقات الصلاة والأذان', () async {
        await open(const PrayerScreen());
        await wait(2200);
        await scrollDown(ms: 800);
        await wait(1300);
        await back();
      }, clean: true);
      await _step('سمّع حفظك بصوتك', () async {
        await open(const TasmeeScreen(page: 3));
        await wait(3300);
        await back();
      }, clean: true);
      await _step('طريقة الحفظ خطوة بخطوة', () async {
        await open(const HifzMethodScreen());
        await wait(3300);
        await back();
      }, clean: true);
    }
    if (part.isEmpty || part == '3') {
      // ---------- part 3: listening, the library, the night look
      await _step('استمع إلى كبار القرّاء', () async {
        await tab('استمع', kTabListen);
        await scrollDown(ms: 900);
        await wait(1000);
        await scrollUp(ms: 800);
        await wait(500);
      }, clean: true);
      await _step('مكتبة التفاسير وكتب أهل العلم', () async {
        await tab('المكتبة', kTabLibrary);
        await wait(600);
        await scrollDown(ms: 900);
        await wait(1000);
        await scrollUp(ms: 800);
        await wait(600);
      }, clean: true);
      await _step('تصميم ليلي مريح للعين', () async {
        AppSettings.I.theme = ReadTheme.night;
        await wait(500);
        await tab('المصحف', kTabMushaf);
        await wait(800);
        await nextPage();
        await wait(1500);
        await tab('تصفح', kTabBrowse);
        await wait(1200);
      }, clean: true);
      await _step('تبيان القرآن', () async {
        await wait(2200);
        AppSettings.I.theme = ReadTheme.day;
      });
      await _step(null, () async {
        await wait(600);
      });
    }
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
          Positioned(
            left: 0,
            right: 0,
            top: MediaQuery.of(context).padding.top + 58,
            child: IgnorePointer(
              child: ValueListenableBuilder<String?>(
                valueListenable: Demo.caption,
                builder: (ctx, t, __) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  transitionBuilder: (c, a) => FadeTransition(
                      opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, -0.25), end: Offset.zero).animate(a), child: c)),
                  child: t == null
                      ? const SizedBox.shrink(key: ValueKey('none'))
                      : Center(
                          key: ValueKey(t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                            decoration: BoxDecoration(
                              color: const Color(0xEE2B2117),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: const Color(0xFFD1B37A), width: 1.2),
                              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 4))],
                            ),
                            child: Text(t,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                    color: const Color(0xFFF3E3C0), fontSize: 19, fontWeight: FontWeight.w800, decoration: TextDecoration.none,
                                    fontFamily: Theme.of(ctx).textTheme.titleMedium?.fontFamily)),
                          ),
                        ),
                ),
              ),
            ),
          ),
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
