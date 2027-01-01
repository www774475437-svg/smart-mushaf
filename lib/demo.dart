// A tour of the app that plays by itself (--dart-define=DEMO=1), for the store pictures and the store video.
// It touches the screen the way a finger does: real touches at real places, so every page behaves as it does for a person.
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide MaterialPageRoute;
import 'ui/page_route.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'data/book_marks.dart';
import 'data/browse_data.dart';
import 'data/kutub.dart';
import 'data/quran.dart';
import 'data/reciters.dart';
import 'data/layout.dart';
import 'data/riwaya.dart';
import 'data/tafsir.dart';
import 'services/audio.dart';
import 'services/hifz_store.dart';
import 'services/prayer_ctl.dart';
import 'services/settings.dart';
import 'ui/adhkar.dart';
import 'ui/ayah_sheet.dart';
import 'ui/book_saved.dart';
import 'ui/fiqh_book.dart';
import 'ui/kutub.dart';
import 'ui/common.dart';
import 'ui/books.dart' show showRiwayaChoice;
import 'ui/hifz_method.dart';
import 'ui/library.dart' show BookReadScreen, TafsirBookScreen;
import 'ui/kalima.dart' show KalimaWordScreen;
import 'services/kalima.dart' show KalimaStore;
import 'data/tafsir_book.dart' show TafsirBook;
import 'ui/arena.dart' show ArenaScreen;
import 'ui/kids.dart' show KidsMap;
import 'services/kids.dart' show KidsStore;
import 'ui/more_screen.dart';
import 'ui/player.dart';
import 'ui/reader.dart' show showReadingOptions;
import 'ui/settings_screen.dart';
import 'ui/prayer_screen.dart';
import 'ui/search.dart';
import 'ui/tasmee.dart';
import 'ui/watch_kit.dart' show WatchBgs;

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
    // the pages may be shown in another language (store pictures per language): its words are looked for too
    final p = findText(s, contains: contains) ?? (tr(s) != s ? findText(tr(s), contains: contains) : null);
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
    // the box of the page on top: the tabs underneath keep their own boxes alive
    EditableTextState? box, any;
    void visit(Element e) {
      if (e is StatefulElement && e.state is EditableTextState) {
        any ??= e.state as EditableTextState;
        if (box == null && (ModalRoute.of(e)?.isCurrent ?? false) && TickerMode.of(e)) box = e.state as EditableTextState;
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    box ??= any;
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
    // the build can carry the part too (--dart-define=PART=shots), when the simulator does not pass it on
    final part = Platform.environment['PART'] ?? const String.fromEnvironment('PART');
    if (const String.fromEnvironment('LOOK') == '1') {
      await _look();
      await mark('end');
      return;
    }
    if (part == 'peek') {
      // ---------- a look at the player, «المشاهدة», the closer page and the new marks
      Future<void> see(String name, Future<void> Function() f, {int settle = 1600}) async {
        try {
          await f().timeout(const Duration(seconds: 50));
        } catch (e) {
          // ignore: avoid_print
          print('DEMO peek "$name" failed: $e');
        }
        finger.value = null;
        caption.value = null;
        await wait(settle);
        await mark(name);
      }

      void home() => BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
      BuildContext? ctx() => BarRoutes.navKey.currentContext;
      final q = QuranData.I;
      mushafRequest.value = (3, null);
      await see('p01_mushaf', () async {
        await wait(2500);
        await tapAt(at(0.5, 0.45));
        await wait(700);
      }, settle: 300);
      await see('p02_mini', () async {
        AudioCtl.I.playRange(q.gOf(2, 6), q.gOf(2, 16));
        await wait(6000);
      }, settle: 300);
      await see('p02b_mini', () async {
        await tapAt(at(0.5, 0.45));
        await wait(700);
      }, settle: 300);
      await see('p03_listen', () async {
        if (ctx() != null) openNowPlaying(ctx()!);
        await wait(3000);
      });
      await see('p04_watch', () async {
        await tapText('مشاهدة');
        await wait(7000);
      });
      await see('p04b_watch_low', () async {
        await wait(400);
        await scrollDown(from: 0.8, to: 0.25);
        await wait(1200);
      });
      await scrollUp();
      await see('p05_setup_sub', () async {
        if (ctx() != null) showWatchSetup(ctx()!, only: 0);
        await wait(1800);
      });
      await back();
      await see('p07_setup_bg', () async {
        if (ctx() != null) showWatchSetup(ctx()!, only: 2);
        await wait(5000);
      });
      await back();
      await see('p08_watch_dunes', () async {
        AppSettings.I.setText('wbg', 's6');
        AppSettings.I.setText('wSub', 'muyassar');
        await wait(6000);
      });
      await see('p08b_nature', () async {
        AppSettings.I.setText('wbg', 'n:sea1');
        AppSettings.I.setText('wSub', '');
        await wait(7000);
      });
      await see('p09_full', () async {
        if (ctx() != null) openWatchFull(ctx()!);
        await wait(5000);
      });
      await see('p10_watch_light', () async {
        await back();
        AppSettings.I.setText('wbg', 's9');
        AppSettings.I.setNum('wFont', 1);
        await wait(4000);
      });
      // a reciter «القرآن كروما» timed word by word: the word now said is lit
      await AudioCtl.I.stop();
      await Reciters.I.loadAll();
      await wait(600);
      Reciters.I.select(Reciters.I.byId('tm:102') != null ? 'tm:102' : 'tm:133');
      AppSettings.I.setText('wbg', 's6');
      AppSettings.I.setNum('wFont', 0);
      AudioCtl.I.playRange(q.gOf(2, 255), q.gOf(2, 256));
      await see('p10b_word_lit', () async {
        await wait(9000);
      });
      await see('p10c_page_mode', () async {
        AppSettings.I.setNum('wMode', 1);
        await wait(5000);
      });
      AppSettings.I.setNum('wMode', 0);
      home();
      await wait(800);
      await see('p10d_mini_small', () async {
        show(kTabMushaf);
        await wait(2500);
        await swipe(at(0.5, 0.7), at(0.5, 0.35), ms: 1400);
      }, settle: 100);
      AudioCtl.I.stop();
      await see('p11_zoom_taj', () async {
        AppSettings.I.setNum('tajweed', 1);
        AppSettings.I.setNum('zoom', 160);
        show(kTabMushaf);
        await wait(9000);
      });
      await see('p12_taj_page', () async {
        AppSettings.I.setNum('zoom', 100);
        AppSettings.I.setNum('tajweed', 2);
        await wait(6000);
      });
      await see('p13_options', () async {
        if (ctx() != null) showReadingOptions(ctx()!);
        await wait(1500);
        await scrollDown();
        await wait(800);
      });
      await back();
      AppSettings.I.setNum('tajweed', 0);
      await see('p14_browse', () async {
        show(kTabBrowse);
        await wait(2500);
      });
      await see('p15_browse2', () async {
        await scrollDown();
        await wait(1200);
      });
      await see('p16_library', () async {
        show(kTabLibrary);
        await wait(2500);
      });
      await see('p17_listen_tab', () async {
        show(kTabListen);
        await wait(2500);
      });
      await see('p18_more', () async {
        await open(MoreScreen(onTab: (_) {}));
        await wait(2000);
      });
      home();
      await see('p19_settings', () async {
        await open(const SettingsScreen());
        await wait(2000);
      });
      home();
      await see('p20_night_watch', () async {
        AppSettings.I.theme = ReadTheme.night;
        AppSettings.I.setText('wbg', 's6');
        AppSettings.I.setNum('wFont', 0);
        show(kTabMushaf);
        await wait(1500);
        AudioCtl.I.playRange(q.gOf(36, 1), q.gOf(36, 12));
        await wait(5000);
      });
      await see('p21_night_page', () async {
        if (ctx() != null) openNowPlaying(ctx()!, watch: true);
        await wait(7000);
      });
      AudioCtl.I.stop();
      await mark('end');
      return;
    }
    if (part == 'shots') {
      // ---------- the still pictures of the store page, each page as a person leaves it
      Future<void> still(String name, Future<void> Function() f) async {
        try {
          await f().timeout(const Duration(seconds: 75));
        } catch (e) {
          // ignore: avoid_print
          print('DEMO still "$name" failed: $e');
        }
        finger.value = null;
        caption.value = null;
        FocusManager.instance.primaryFocus?.unfocus();
        await wait(1600);
        await mark(name);
      }

      void home() => BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
      await still('01_mushaf', () async {
        show(kTabMushaf);
        await wait(2500);
        // the floating glass buttons over the page are part of the picture
        await tapAt(at(0.5, 0.62));
        await wait(1200);
      });
      // in the middle of a recitation: what he read is uncovered, a slip in red, a word he was told in gold, and the
      // rest of the page is still covered
      await still('02_tasmee', () async {
        AppSettings.I.tasTourSeen = true;
        TasmeeScreen.peekOn = true;
        TasmeeScreen.peekRead = (71, {22, 23, 50}, {37});
        await open(const TasmeeScreen(page: 3));
        await wait(1400);
      });
      TasmeeScreen.peekOn = false;
      TasmeeScreen.peekRead = null;
      home();
      // «سمّع»: the day's page of the section with what he memorizes chosen, then its page of reciting
      await still('21_samme', () async {
        final h = HifzStore.I;
        await h.load();
        if (h.pool().isEmpty) h.choose({for (var j = 29; j <= 30; j++) ...HifzStore.quartersOfJuz(j)}, {18, 36, 67});
        AppSettings.I.setNum('maxKeep', 1);
        hifzTab.value = 0;
        show(kTabHifz);
        await wait(2600);
      });
      await still('22_samme_recite', () async {
        hifzTab.value = 0;
        await wait(1800);
      });
      hifzTab.value = 0;
      await still('03_browse', () async {
        show(kTabBrowse);
        await wait(2500);
      });
      await still('04_ayah', () async {
        show(kTabMushaf);
        await wait(1500);
        final ctx = BarRoutes.navKey.currentContext;
        if (ctx != null) showAyahSheet(ctx, 5);
        await wait(3000);
      });
      home();
      await still('05_listen', () async {
        show(kTabListen);
        await wait(2500);
      });
      await still('06_library', () async {
        show(kTabLibrary);
        await wait(2500);
      });
      await still('07_prayer', () async {
        await open(const PrayerScreen());
        await wait(3000);
      });
      home();
      await still('08_adhkar', () async {
        await open(const AdhkarScreen());
        await wait(2500);
      });
      home();
      await still('09_durar', () async {
        show(kTabDurar);
        await wait(5000);
      });
      // ---- added 2026-12-31: more places for the store pictures (he asked for more after the first one) ----
      await still('16_kalima', () async {
        // one word's own page, a picture with no living being in it (the seal of «خَتَمَ»): the list's first
        // picture shows a man's hands, and nothing of a living being goes into the store's pictures
        await KalimaStore.I.load();
        final l = KalimaStore.I.items;
        final k = l.indexWhere((x) => x.s == 2 && x.a == 7 && x.words.replaceAll(RegExp('[\u064B-\u0652\u0670]'), '').contains('ختم'));
        if (k < 0) throw 'the word was not found';
        // its picture is brought first (tried again where the network was slow), so the page is never caught empty
        for (var i = 0; i < 4; i++) {
          final f = await KalimaStore.I.file(l[k]).timeout(const Duration(seconds: 12), onTimeout: () => null);
          if (f != null) break;
          await wait(1500);
        }
        await open(KalimaWordScreen(items: l, index: k));
        await wait(7000);
      });
      home();
      await still('17_book', () async {
        AppSettings.I.setNum('bkLeaf_saadi', -1);
        AppSettings.I.setNum('bkAt_saadi', 1);
        // the book is laid out into its pages before it is opened, so the picture is of the page and not of the wait
        await TafsirBook.of(TafsirService.I.byId('saadi')).timeout(const Duration(seconds: 50));
        await open(TafsirBookScreen(t: TafsirService.I.byId('saadi')));
        await wait(9000);
      });
      home();
      await still('18_arena', () async {
        await open(const ArenaScreen());
        await wait(7000);
      });
      home();
      // the children's road: kept as a bare still only; it enters the store pictures when he opens it in the stores
      await still('20_kids', () async {
        KidsStore.debugOn = true;
        await KidsStore.I.load();
        KidsStore.I.introSeen = true;
        await open(const KidsMap());
        await wait(6000);
      });
      KidsStore.debugOn = false;
      home();
      // ---- the pages that set the app apart ----
      await still('13_tafsir', () async {
        AppSettings.I.setNum('bkAt_muyassar', 1);
        await open(BookReadScreen(t: TafsirService.I.byId('muyassar')));
        await wait(5000);
      });
      home();
      await still('14_riwaya', () async {
        show(kTabMushaf);
        await wait(1200);
        final c = BarRoutes.navKey.currentContext;
        if (c != null) showRiwayaChoice(c);
        await wait(3000);
      });
      home();
      await wait(600);
      // another reading in the mushaf's own place: its files are brought first, and the picture is
      // taken only if they came
      try {
        await RiwayaService.I.download(riwayaById('warsh')).timeout(const Duration(seconds: 60));
        if (await MushafLayout.I.setRiwaya('warsh')) {
          AppSettings.I.riwaya = 'warsh';
          await still('15_riwaya_page', () async {
            show(kTabMushaf);
            mushafRequest.value = (3, null);
            await wait(3000);
            await tapAt(at(0.5, 0.62));
            await wait(1200);
          });
          await MushafLayout.I.setRiwaya('hafs');
          AppSettings.I.riwaya = 'hafs';
          await wait(800);
        }
      } catch (e) {
        // ignore: avoid_print
        print('DEMO riwaya page skipped: $e');
      }
      await still('12_watch', () async {
        show(kTabMushaf);
        mushafRequest.value = (3, null);
        await wait(1500);
        // stars over a lake, brought before the page opens; where they do not come, the app's own sunset
        await WatchBgs.I.load();
        for (var i = 0; i < 40 && WatchBgs.I.library.isEmpty; i++) {
          await wait(250);
        }
        final lake = WatchBgs.I.library.where((b) => b.id == 'n:night1').firstOrNull;
        AppSettings.I.setText('wbg', lake == null ? 's6' : lake.id);
        AppSettings.I.setText('wSub', 'muyassar');
        final q = QuranData.I;
        AudioCtl.I.playRange(q.gOf(2, 6), q.gOf(2, 16));
        await wait(5000);
        final c = BarRoutes.navKey.currentContext;
        if (c != null) openNowPlaying(c, watch: true);
        await wait(5000);
        // An ayah passes softly into the next, and a picture taken in that moment shows the two over each other
        // (it happened, and it stood in the store). So the next ayah is waited for, and the picture is taken after
        // it has settled and long before it ends.
        final was = AudioCtl.I.currentG;
        for (var i = 0; i < 200 && AudioCtl.I.currentG == was; i++) {
          await wait(100);
        }
        await wait(600);
      });
      try {
        await AudioCtl.I.stop();
      } catch (_) {}
      home();
      mushafRequest.value = (562, null);
      await wait(1200);
      await still('10_night', () async {
        AppSettings.I.theme = ReadTheme.night;
        await wait(600);
        show(kTabMushaf);
        await wait(3500);
      });
      await still('11_night_browse', () async {
        show(kTabBrowse);
        await wait(2500);
      });
      AppSettings.I.theme = ReadTheme.day;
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
      await _step('«درر»: فوائد القرّاء من القرآن وكتب العلم', () async {
        await tab('درر', kTabDurar);
        await wait(2600);
        await scrollDown(ms: 900);
        await wait(1200);
        await scrollUp(ms: 700);
        await wait(500);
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
                // a film made for editing carries its words outside the phone, not on the screen
                builder: (ctx, t, __) => const bool.fromEnvironment('DEMO_CAPS', defaultValue: true) == false
                    ? const SizedBox.shrink()
                    : AnimatedSwitcher(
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
