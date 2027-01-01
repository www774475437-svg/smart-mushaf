import 'dart:async';

import 'package:flutter/material.dart' hide Icon;

import '../services/settings.dart';
import '../services/tr.dart';
import 'books.dart' show HintCard;
import 'common.dart';

/// The tips of the app, every one the same card («تلميحة»), each shown once, one at a time: when one
/// is closed the next waiting one comes up after a moment. They float above the bottom of the page.
class Hints {
  static final List<(String, double, Widget Function(VoidCallback close))> _wait = [];
  static OverlayEntry? _entry;
  static String? _now;

  /// Shows the tip [id] once, if it has not been closed before; [over] is what it stands above at the foot of the page.
  static void show(BuildContext context, String id, String text, {IconData icon = Sf.touch_app_rounded, double over = 104}) {
    if (AppSettings.I.hintSeen(id)) return;
    card(context, id, (close) => HintCard(id: id, text: text, icon: icon, onClose: close), over: over);
  }

  /// Any small card shown in the tips' own place and turn, one at a time: [build] is given what takes it away.
  static void card(BuildContext context, String id, Widget Function(VoidCallback close) build, {double over = 104}) {
    if (_now == id || _wait.any((w) => w.$1 == id)) return;
    _wait.add((id, over, build));
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay != null && _entry == null) Timer(const Duration(milliseconds: 700), () => _next(overlay));
  }

  /// Takes a tip off the screen while it is not closed (its page has gone); it comes again later.
  static void drop(String id) {
    _wait.removeWhere((w) => w.$1 == id);
    if (_now == id) {
      _entry?.remove();
      _entry = null;
      _now = null;
      // a page calls this while it is being taken down: the arrow is told just after
      scheduleMicrotask(() => MoreBelow.tip.value = _entry != null);
    }
  }

  static void _next(OverlayState overlay) {
    if (_entry != null || !overlay.mounted) return;
    while (_wait.isNotEmpty && AppSettings.I.hintSeen(_wait.first.$1)) {
      _wait.removeAt(0);
    }
    if (_wait.isEmpty) return;
    final (id, over, build) = _wait.removeAt(0);
    _now = id;
    late OverlayEntry e;
    e = OverlayEntry(
      builder: (ctx) {
        final mq = MediaQuery.of(ctx);
        return Positioned(
          left: 14,
          right: 14,
          bottom: mq.padding.bottom + over,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child)),
            child: Directionality(
              textDirection: uiRtl ? TextDirection.rtl : TextDirection.ltr,
              child: Material(
                type: MaterialType.transparency,
                child: build(() {
                  // a second press while it is going, or a press just as its page took it away: it is gone already
                  if (!identical(_entry, e)) return;
                  e.remove();
                  _entry = null;
                  _now = null;
                  MoreBelow.tip.value = false;
                  Timer(const Duration(milliseconds: 900), () => _next(overlay));
                }),
              ),
            ),
          ),
        );
      },
    );
    _entry = e;
    overlay.insert(e);
    MoreBelow.tip.value = true;
  }

  /// The tips of the main sections, each shown when its section is opened (and taken away if it is left).
  static const Map<int, (String, String, IconData)> _tabTips = {
    kTabBrowse: ('home_mic', 'بطاقة «التسميع» هنا تفتح التسميع على آخر صفحة قرأتها، أو على سورة أو جزء.', Sf.mic_rounded),
    kTabLibrary: ('library_long', 'اضغط مطوّلًا على أي كتاب نزّلته لتحذفه من جوالك، ويبقى في المكتبة لتنزّله متى شئت.', Sf.touch_app_rounded),
    kTabDurar: ('durar_add', 'لتضيف درّة: افتح كتابًا من المكتبة، وظلّل النص الذي أعجبك، ثم اضغط علامة «درر».', Sf.auto_stories_outlined),
  };

  /// The tips of the pages of «سمّع», each on its own page of the section (asked 2027-01-01: tips for what was added).
  static const Map<int, (String, String, IconData)> _hifzTips = {
    0: ('samme_bar', 'الشريط في الأسفل ينقلك بين صفحات «سمّع»: اليوم، تسميع، اختبار، أخطائي.', Sf.touch_app_rounded),
    1: ('samme_ring', 'الحلقة حول دائرة التسميع تمتلئ كلما سمّعت صفحة من مراجعة اليوم، وتكتمل إذا أتممتها.', Sf.mic_rounded),
    2: ('samme_tests', 'اختر من أعلى الصفحة ما تُسأل منه وعدد الأسئلة، فيسري على الاختبارات تحته. واضغط نوعًا أو جزءًا على البطاقة لتبدأ به مباشرة.', Sf.tune_rounded),
    3: ('samme_slips', 'اضغط نوع الخطأ لترى مواضعه وحدها، وسمّع أي موضع من هنا دون أن تدخل.', Sf.touch_app_rounded),
  };

  static (String, String, IconData)? _tipOf(int tab) => tab == kTabHifz ? _hifzTips[hifzTab.value] : _tabTips[tab];

  static bool _tabsOn = false;

  /// Follows the main sections from the app's first page on.
  static void followTabs(BuildContext context) {
    if (_tabsOn) return;
    _tabsOn = true;
    void on() {
      final t = rootTab.value;
      final tip = _tipOf(t);
      for (final e in [..._tabTips.values, ..._hifzTips.values]) {
        if (e.$1 != tip?.$1) drop(e.$1);
      }
      if (tip != null && context.mounted && _depth <= 1) show(context, tip.$1, tr(tip.$2), icon: tip.$3);
    }

    _onTab = on;

    rootTab.addListener(on);
    hifzTab.addListener(on);
    // «تصفح» is the first section seen, so its own tip is offered once the first windows of the app
    // (the welcome, the permissions) have gone: it floats over the page like the rest and takes the
    // place of no card
    Future.delayed(const Duration(seconds: 4), () {
      if (context.mounted && _depth <= 1) on();
    });
  }

  /// How many pages stand open (the sections themselves are one). A section's tip belongs to that section's
  /// own page: it leaves when another page or window covers it, and comes back when the section shows again.
  static int _depth = 0;
  static VoidCallback? _onTab;
  static final NavigatorObserver routes = _HintRoutes();

  static void _moved(int by) {
    _depth = (_depth + by).clamp(0, 99);
    if (_depth > 1) {
      for (final e in [..._tabTips.values, ..._hifzTips.values]) {
        drop(e.$1);
      }
    } else if (by < 0) {
      Timer(const Duration(milliseconds: 500), () {
        if (_depth <= 1) _onTab?.call();
      });
    }
  }

  /// «أعد التلميحات»: every tip shows again, once each.
  static void reset() => AppSettings.I.resetHints();
}

class _HintRoutes extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => Hints._moved(1);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => Hints._moved(-1);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => Hints._moved(-1);
}
