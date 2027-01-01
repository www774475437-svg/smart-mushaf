import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoSliverRefreshControl, RefreshIndicatorMode;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';
import '../services/notices.dart';
import '../services/share.dart';

import '../services/lite.dart';
import '../services/settings.dart';
import 'common.dart';

/// The calm brown of the app's icons and marks.
Color brownOf(BuildContext c) => accentOf(isDark(c));

Color softInk(BuildContext c) => isDark(c) ? const Color(0xFFB9AE96) : const Color(0xFF8C8577);

/// The two sections keep their own hue at the same depth: gold for the adhkar, green for the supplications.
const Color adhkarTone = Color(0xFFB07A2A);
const Color duaTone = Color(0xFF2F6F5E);

/// [tone] laid softly over the card surface.
Color tintOf(BuildContext c, Color tone, [double a = 0.10]) =>
    Color.alphaBlend(tone.withValues(alpha: isDark(c) ? a * 1.6 : a), Theme.of(c).colorScheme.surface);

/// The page background: the app's own on every page (a section keeps its colour in its icons, not its ground).
Color pageTint(BuildContext c, Color tone) => Theme.of(c).scaffoldBackgroundColor;

/// A white rounded card with a faint shadow, the body of every page under «تصفح».
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;

  /// A colour that melts into the white from one corner, as on the adhkar and dua cards.
  final Color? tint;
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.radius = 22, this.tint});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = color ?? Theme.of(context).colorScheme.surface;
    final t = tint;
    final box = Container(
      decoration: BoxDecoration(
        color: t == null ? face : null,
        gradient: t == null
            ? null
            : LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [Color.alphaBlend(t.withValues(alpha: dark ? 0.26 : 0.13), face), face],
              ),
        borderRadius: BorderRadius.circular(radius),
        border: t == null ? null : Border.all(color: t.withValues(alpha: dark ? 0.26 : 0.16)),
        // a weak phone drawn the light way is spared the soft shadow under every card
        boxShadow: dark || Lite.on.value ? null : const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    return onTap == null ? box : Pulse(low: 0.97, child: box);
  }
}

/// A heading above a group of cards.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      child: Row(children: [
        Expanded(child: Text(tr(text), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// The words, and the accent, of what stands on a head pane: read from the page itself, so the pane is
/// light on a light page and dark on a dark one, and its words are always plain on it.
Color paneInk(BuildContext c) => Theme.of(c).colorScheme.onSurface;
Color paneTone(BuildContext c) => brownOf(c);

/// The pane that heads a page of doing (reciting, a test, a book, the day's prayer). It was a warm dark
/// pane; he asked for the look of «الاختبارات» instead: the page's own face with the app's colour
/// melting in from one corner, a fine edge and a soft shadow, the same in every page that has one.
/// (The name is kept, so every page that heads itself with it changes together.)
class DarkHead extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const DarkHead({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 16)});

  /// The pale gold of words and marks on a truly dark surface.
  static const Color gold = Color(0xFFF1D9A6);

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = Theme.of(context).colorScheme.surface;
    final t = brownOf(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          stops: const [0, 0.55, 1],
          // plain as the other cards, with only a breath of the app's colour at one corner
          colors: [
            Color.alphaBlend(t.withValues(alpha: dark ? 0.10 : 0.045), face),
            Color.alphaBlend(t.withValues(alpha: dark ? 0.04 : 0.012), face),
            face,
          ],
        ),
        border: Border.all(color: t.withValues(alpha: dark ? 0.14 : 0.07)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.28 : 0.05), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// A choice on a head pane: its name small above it, and the choice itself under the name.
class DarkField extends StatelessWidget {
  final String label;
  final Widget child;
  const DarkField({super.key, required this.label, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 1),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: isDark(context) ? 0.35 : 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: paneInk(context).withValues(alpha: 0.09)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label, maxLines: 1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: paneTone(context), height: 1.3)),
          ),
          child,
        ]),
      );
}

/// The button of the head panes: the one press that begins what the pane is about, in the app's own
/// colour with its words plain on it.
class GoldButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  const GoldButton({super.key, required this.label, this.icon, this.onTap, this.height = 52});
  @override
  Widget build(BuildContext context) => SoftButton(label: label, icon: icon, height: height, onTap: onTap == null
      ? null
      : () {
          HapticFeedback.selectionClick();
          onTap!();
        });
}

/// What tells one test from another wherever it shows: its own mark and colour, its name, and a line
/// about what it asks.
class TestLook {
  final IconData icon;
  final Color tone;
  final String name, line;
  const TestLook(this.icon, this.tone, this.name, this.line);
}

const kLookComplete = TestLook(Sf.quiz_rounded, Color(0xFFE08A1E), 'اختبار أكمل الآية', 'اختر تكملة الآية أو الآية التي بعدها');
const kLookAlike = TestLook(Sf.difference_rounded, Color(0xFF5856D6), 'اختبار المتشابهات', 'الآيات التي يشتبه بعضها ببعض');
const kLookHifz = TestLook(Sf.school_rounded, Color(0xFF2E9E5B), 'اختبار الحفظ', 'ثمانية أنواع: التالية والسابقة والكلمة الناقصة والترتيب وغيرها');
const kLookMistakes = TestLook(Sf.fact_check_rounded, Color(0xFFD0483F), 'أسئلة أخطائي', 'ما أخطأت فيه يعود أسئلةً حتى تتقنه');
const kLookFirst = TestLook(Sf.format_quote_rounded, Color(0xFF1F8FA6), 'اختبار أول الآية', 'يظهر أول الآية وتكملها من حفظك');

/// The looks of the tests of QuizScreen, by its kind.
const List<TestLook> kQuizLooks = [kLookComplete, kLookAlike, kLookHifz, kLookMistakes];

/// The head of a test's page: its mark in its own colour, its name and what it asks, so that no test
/// is taken for another; what the page adds (the result so far) lies under them in the same card.
class TestHead extends StatelessWidget {
  final TestLook look;
  final String? line;
  final Widget? below;
  const TestHead({super.key, required this.look, this.line, this.below});
  @override
  Widget build(BuildContext context) => SoftCard(
        tint: look.tone,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            TintSquare(look.icon, look.tone, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(look.name), style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, height: 1.5)),
                Text(line ?? tr(look.line), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ]),
            ),
          ]),
          if (below != null) ...[const SizedBox(height: 12), below!],
        ]),
      );
}

/// Rows of a list inside one card, each with a title and an arrow.
class RowsCard extends StatelessWidget {
  final List<(String, String?, VoidCallback)> rows;
  final Color? tone;
  const RowsCard(this.rows, {super.key, this.tone});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      // the app's own white card on every page; the colour of a section is kept for its icons only
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            InkWell(
              onTap: rows[i].$3,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 12, 15),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(rows[i].$1), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                      if (rows[i].$2 != null)
                        Text(tr(rows[i].$2!), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
                    ]),
                  ),
                  FwdIcon(color: softInk(context)),
                ]),
              ),
            ),
            if (i < rows.length - 1) Divider(height: 1, indent: 18, endIndent: 18, color: dark ? Colors.white10 : Colors.black12),
          ],
        ]),
      ),
    );
  }
}

/// The size of the reading text in these pages, kept between visits.
double readSize() => AppSettings.I.numOf('readSize', 22).toDouble();

/// The size of the writing, as the iPhone marks it: a touch makes the text one step larger, and after the
/// largest it goes back to the smallest. In a top line it sits in the pane of glass with the other marks.
class TextSizeButton extends StatelessWidget implements PaneMarks {
  const TextSizeButton({super.key});

  static void _step() {
    const steps = [18, 20, 22, 25, 28, 32];
    final now = AppSettings.I.numOf('readSize', 22);
    final i = steps.indexOf(now);
    AppSettings.I.setNum('readSize', steps[(i + 1) % steps.length]);
  }

  @override
  List<(Widget, VoidCallback?, String?, Color?)> marksFor(BuildContext context) => [(const SizeMark(), _step, tr('حجم الخط'), null)];

  @override
  Widget build(BuildContext context) => IconButton(tooltip: tr('حجم الخط'), onPressed: _step, icon: const SizeMark());
}

/// The mark of the size of the letters: the letter of the app's own language small and large («ع ع» in
/// Arabic, «A A» only where the interface is in English), the same mark wherever the size is changed.
class SizeMark extends StatelessWidget {
  const SizeMark({super.key});
  @override
  Widget build(BuildContext context) {
    final c = brownOf(context);
    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(tr('ع'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c, height: 1.2)),
      const SizedBox(width: 2),
      Text(tr('ع'), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: c, height: 1.2)),
    ]);
  }
}

/// Small quiet buttons under a text: copy and share. In a top line they sit in its pane of glass.
class CopyShare extends StatelessWidget implements PaneMarks {
  final String text;
  const CopyShare(this.text, {super.key});

  @override
  List<(Widget, VoidCallback?, String?, Color?)> marksFor(BuildContext context) => [
        (const Icon(Sf.copy_rounded), () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) toast(context, tr('تم النسخ'));
        }, tr('نسخ'), null),
        (const Icon(Sf.ios_share_rounded), () => Share.share(text), tr('مشاركة'), null),
      ];

  @override
  Widget build(BuildContext context) {
    final c = softInk(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tr('نسخ'),
        icon: Icon(Sf.copy_rounded, size: 19, color: c),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) toast(context, tr('تم النسخ'));
        },
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tr('مشاركة'),
        icon: Icon(Sf.ios_share_rounded, size: 19, color: c),
        onPressed: () => Share.share(text),
      ),
    ]);
  }
}

/// A rounded square with a mark, for the cards of «استكشف»: full colour with a white mark when small,
/// a pale wash with the mark in the colour when large.
class TintSquare extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  /// Full colour with a white mark at any size: the cards of «تصفح» keep it, as he asked.
  final bool full;
  const TintSquare(this.icon, this.color, {super.key, this.size = 42, this.full = false});
  @override
  Widget build(BuildContext context) {
    // the large marks (at the head of a card) are drawn quietly: a pale wash of the colour with the mark
    // in the colour itself, flat, with no gradient and no white mark on a full colour. The small ones in
    // the rows stay full, as in the system's own settings, and so do the cards of «تصفح».
    if (size >= 44 && !full) {
      final dark = isDark(context);
      final ink = dark ? Color.lerp(color, Colors.white, 0.30)! : Color.lerp(color, Colors.black, 0.10)!;
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: dark ? 0.24 : 0.12),
          borderRadius: BorderRadius.circular(size * 0.30),
          border: Border.all(color: color.withValues(alpha: dark ? 0.34 : 0.18)),
        ),
        child: Icon(icon, color: ink, size: size * 0.50),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, 0.24)!.withValues(alpha: 0.90), color.withValues(alpha: 0.80)]),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.8),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.55),
    );
  }
}

/// The colour of a list's marks: one colour for the whole app (the app's own), as he asked, so no
/// page or row has a colour of its own. The number is kept so every list reads the same way.
Color listTone(int i) {
  const tones = [0xFF007AFF, 0xFFFF9500, 0xFF34C759, 0xFFAF52DE, 0xFFFF2D55, 0xFF30B0C7, 0xFF5856D6, 0xFFA2845E, 0xFF00C7BE, 0xFFFF3B30, 0xFF32ADE6];
  return Color(tones[i % tones.length]);
}

/// A round face in its own colour with a bright rim and a light from above, the same build as the
/// faces of the adhkar and dua cards. The cards of «استكشف» carry it.
class Orb extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const Orb(this.icon, this.color, {super.key, this.size = 50});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, 0.16)!, color]),
        border: Border.all(color: Colors.white.withValues(alpha: isDark(context) ? 0.35 : 0.92), width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// Shown while a data file is being read, and when it could not be read.
class LoadingBody extends StatelessWidget {
  final bool failed;
  const LoadingBody({super.key, this.failed = false});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: failed
          ? Padding(padding: EdgeInsets.all(30), child: Text(tr('تعذّر فتح هذا القسم'), textAlign: TextAlign.center))
          : const CircularProgressIndicator(strokeWidth: 2.5),
    );
  }
}

/// The top of a main page: its name large, and a white pill of small buttons at the other end.
class BigHead extends StatelessWidget {
  final String title;
  final List<(IconData, String, VoidCallback)> actions;
  const BigHead(this.title, {super.key, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    return Padding(
      // the buttons sit where the top buttons of every other page sit: 14 from the edge, their
      // middle 28 below the top; the big name beside them on the same line
      padding: const EdgeInsets.fromLTRB(14, 6, 16, 4),
      child: Row(children: [
        Expanded(child: Text(tr(title), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.3))),
        if (actions.isNotEmpty) TopMorph(side: 'trail', child: HeadPane(actions)),
      ]),
    );
  }
}

/// The bell of the sections, between the search and the settings: a small red number stands on it, how
/// many he has not seen.
const IconData kBell = Sf.notifications_none_rounded;

class BellMark extends StatelessWidget {
  final Color? color;
  const BellMark({super.key, this.color});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: Notices.I.unread,
        builder: (_, n, __) => Center(
          child: Badge(
              isLabelVisible: n > 0,
              backgroundColor: const Color(0xFFFF3B30),
              textColor: Colors.white,
              largeSize: 15,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              textStyle: const TextStyle(fontSize: 10, height: 1, fontWeight: FontWeight.w700),
              label: Text(n > 9 ? '9+' : '$n'),
              child: Icon(kBell, size: kTopIcon, color: color)),
        ),
      );
}

/// The buttons at the top of a main page in one pane of glass, the same size as the top buttons of every
/// other page: 42 high, each mark 40 wide.
class HeadPane extends StatelessWidget {
  final List<(IconData, String, VoidCallback)> actions;
  const HeadPane(this.actions, {super.key});
  @override
  Widget build(BuildContext context) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    return Pulse(
      low: 0.94,
      child: Glass(
        radius: kTopH / 2,
        child: SizedBox(
          height: kTopH,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 4),
            for (final a in actions)
              Tooltip(
                message: a.$2,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    a.$3();
                  },
                  child: SizedBox(width: 42, height: kTopH, child: a.$1 == kBell ? BellMark(color: ink) : Icon(a.$1, size: kTopIcon, color: ink)),
                ),
              ),
            const SizedBox(width: 4),
          ]),
        ),
      ),
    );
  }
}

/// A main page. Its big title rides up with what is under it; then a small title takes its place
/// at the top with the same buttons and a way back to the mushaf, the search box stays floating
/// under it as a pane of glass, and the page fades softly beneath. A pull from the top turns the
/// ring round the app's mark and refreshes the page.
class HeadedList extends StatefulWidget {
  final Widget head;
  final EdgeInsetsGeometry? padding;
  final List<Widget> children;

  /// The search field of the page: it scrolls up with the title, then stays floating.
  final Widget? search;
  final Future<void> Function()? onRefresh;
  const HeadedList({super.key, required this.head, this.padding, required this.children, this.search, this.onRefresh});
  @override
  State<HeadedList> createState() => _HeadedListState();
}

class _HeadedListState extends State<HeadedList> {
  static const double _headH = 66, _barH = 54, _searchH = 58;
  final _sc = ScrollController();
  final _off = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _sc.addListener(_sync);
  }

  /// The room the ring holds open at the top while the page refreshes: what is under it stands that much
  /// lower, so the floating search and the small bar must know of it, or they would cover the big title and
  /// its buttons until the refresh ends.
  static const double _hold = 64;
  double _pulled = 0;
  void _sync() {
    if (!mounted) return;
    final o = _sc.hasClients ? _sc.offset : 0.0;
    final held = _pulled - math.max(0.0, -o) > _hold / 2;
    _off.value = held ? o - _hold : o;
  }

  @override
  void dispose() {
    _sc.dispose();
    _off.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final f = widget.onRefresh;
    if (f != null) {
      await f();
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 650));
      AppSettings.I.poke();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final dark = isDark(context);
    final head = widget.head;
    final title = head is BigHead ? head.title : '';
    final actions = head is BigHead ? head.actions : const <(IconData, String, VoidCallback)>[];
    final search = widget.search;
    return Stack(children: [
      CustomScrollView(
        controller: _sc,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverRefreshControl(
            refreshTriggerPullDistance: 96,
            refreshIndicatorExtent: _hold,
            onRefresh: _refresh,
            builder: (context, mode, pulled, trigger, extent) {
              // told after the page is laid out, when the place of the scroll is settled
              if (pulled != _pulled) {
                _pulled = pulled;
                WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
              }
              return _PullMark(mode: mode, t: (pulled / trigger).clamp(0.0, 1.0));
            },
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: _headH,
              // the big title's buttons go over to an opened page while they show; once the small bar has
              // taken their place, it is the small bar's that go
              child: ValueListenableBuilder<double>(
                valueListenable: _off,
                child: head,
                builder: (context, off, head) => HeroMode(enabled: ((off - 22) / 30) < 0.5, child: head!),
              ),
            ),
          ),
          if (search != null) const SliverToBoxAdapter(child: SizedBox(height: _searchH)),
          SliverPadding(padding: widget.padding ?? EdgeInsets.zero, sliver: SliverList(delegate: SliverChildListDelegate(widget.children))),
        ],
      ),
      ValueListenableBuilder<double>(
        valueListenable: _off,
        builder: (context, off, _) {
          // 0 while the big title shows, 1 when the small one has taken its place
          final t = ((off - 22) / 30).clamp(0.0, 1.0);
          final pinTop = search == null ? 0.0 : (_headH - off < _barH ? _barH : _headH - off);
          final shade = _barH + (search == null ? 0 : _searchH) + 22;
          return Stack(children: [
            if (t > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: shade,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: t,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, 0.62, 1],
                          colors: [bg, bg.withValues(alpha: 0.92), bg.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (t > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _barH,
                child: IgnorePointer(
                  ignoring: t < 0.6,
                  child: Opacity(
                    opacity: t,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                      child: Row(children: [
                        HeroMode(enabled: t >= 0.5, child: const TopMorph(side: 'lead', child: ToMushafButton())),
                        Expanded(
                          child: Text(tr(title),
                              textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        ),
                        if (actions.isNotEmpty)
                          HeroMode(enabled: t >= 0.5, child: TopMorph(side: 'trail', child: HeadPane(actions)))
                        else
                          const SizedBox(width: kTopH),
                      ]),
                    ),
                  ),
                ),
              ),
            if (search != null)
              Positioned(
                top: pinTop,
                left: 16,
                right: 16,
                height: _searchH - 8,
                child: Glass(radius: 18, tint: t > 0 ? 0.92 : 1.25, lifted: t > 0, child: Center(child: search)),
              ),
          ]);
        },
      ),
    ]);
  }
}

/// The mark shown while the page is pulled from the top: a small crystal disc that grows out of the top
/// with the pull, a ring that fills around it, and a drawn mushaf inside that opens as the finger goes
/// down. At the full pull the phone ticks; while the page refreshes the ring turns; a tick ends it.
class _PullMark extends StatefulWidget {
  final RefreshIndicatorMode mode;
  final double t;
  const _PullMark({required this.mode, required this.t});
  @override
  State<_PullMark> createState() => _PullMarkState();
}

class _PullMarkState extends State<_PullMark> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  bool get _turning => widget.mode == RefreshIndicatorMode.refresh || widget.mode == RefreshIndicatorMode.armed;

  @override
  void initState() {
    super.initState();
    if (_turning) _spin.repeat();
  }

  @override
  void didUpdateWidget(_PullMark old) {
    super.didUpdateWidget(old);
    if (widget.mode != old.mode) {
      // the full pull is felt under the finger
      if (widget.mode == RefreshIndicatorMode.armed) HapticFeedback.mediumImpact();
      if (_turning && !_spin.isAnimating) _spin.repeat();
      if (!_turning && _spin.isAnimating) _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final done = widget.mode == RefreshIndicatorMode.done;
    return LayoutBuilder(builder: (context, c) {
      // it is never cut: it grows with the room the pull has opened, up to its full size
      final size = math.min(52.0, c.maxHeight - 6);
      if (size < 14) return const SizedBox.shrink();
      return Center(
        child: Opacity(
          opacity: done ? 0.75 : (0.35 + 0.65 * widget.t),
          child: SizedBox(
            width: size,
            height: size,
            child: Glass(
              radius: size / 2,
              tint: 1.15,
              child: Stack(fit: StackFit.expand, children: [
                // the app's own icon, as it was, seen through the glass rather than laid over it
                Padding(
                  padding: EdgeInsets.all(size * 0.19),
                  child: Opacity(
                    opacity: 0.72,
                    child: ClipOval(
                      child: Image.asset('assets/images/logo.png',
                          fit: BoxFit.cover, cacheWidth: 160, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                    ),
                  ),
                ),
                // a thin light over it, so it reads as crystal
                Padding(
                  padding: EdgeInsets.all(size * 0.19),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.34), Colors.white.withValues(alpha: 0.0)], stops: const [0, 0.62]),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 0.8),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: _spin,
                  builder: (_, __) => CustomPaint(
                    painter: _PullInk(
                        t: done ? 1 : widget.t, turn: _turning ? _spin.value : null, done: done, book: false, ink: brown, gold: Color.lerp(brown, const Color(0xFFC9A24A), 0.65)!),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

class _PullInk extends CustomPainter {
  final double t;
  final double? turn;
  final bool done;

  /// Whether the drawn mushaf stands in the middle; without it only the ring is drawn, around the
  /// app's icon.
  final bool book;
  final Color ink, gold;
  _PullInk({required this.t, required this.turn, required this.done, required this.ink, required this.gold, this.book = true});

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - s.width * (book ? 0.11 : 0.095);
    final sw = s.width * (book ? 0.062 : 0.052);
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = sw..color = ink.withValues(alpha: 0.13));
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: [gold, ink, gold], transform: GradientRotation((turn ?? 0) * 2 * math.pi - math.pi / 2)).createShader(rect);
    if (turn != null) {
      canvas.drawArc(rect, turn! * 2 * math.pi - math.pi / 2, math.pi * 0.62, false, arc);
    } else if (t > 0.02) {
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * (done ? 1 : t * 0.97), false, arc);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.036
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    if (!book) return;
    if (done) {
      // refreshed: a tick
      final u = s.width * 0.11;
      canvas.drawPath(Path()..moveTo(c.dx - u, c.dy)..lineTo(c.dx - u * 0.25, c.dy + u * 0.75)..lineTo(c.dx + u * 1.05, c.dy - u * 0.7), line);
      return;
    }
    // the mushaf: two leaves that open with the pull, each with two faint lines of writing
    final open = 0.30 + 0.70 * Curves.easeOut.transform(t.clamp(0.0, 1.0));
    final w = s.width * 0.205 * open, h = s.width * 0.25, lift = s.width * 0.035 * open;
    for (final d in const [1.0, -1.0]) {
      final leaf = Path()
        ..moveTo(c.dx, c.dy - h / 2 + lift)
        ..quadraticBezierTo(c.dx + d * w * 0.5, c.dy - h / 2 - lift, c.dx + d * w, c.dy - h / 2)
        ..lineTo(c.dx + d * w, c.dy + h / 2 - lift)
        ..quadraticBezierTo(c.dx + d * w * 0.5, c.dy + h / 2 - lift * 2, c.dx, c.dy + h / 2);
      canvas.drawPath(leaf, Paint()..style = PaintingStyle.fill..color = ink.withValues(alpha: 0.07));
      canvas.drawPath(leaf, line);
      if (open > 0.7) {
        final faint = Paint()
          ..strokeWidth = s.width * 0.022
          ..strokeCap = StrokeCap.round
          ..color = ink.withValues(alpha: 0.38 * (open - 0.7) / 0.3);
        for (final y in [-h * 0.14, h * 0.10]) {
          canvas.drawLine(Offset(c.dx + d * w * 0.28, c.dy + y), Offset(c.dx + d * w * 0.76, c.dy + y - lift * 0.4), faint);
        }
      }
    }
    canvas.drawLine(Offset(c.dx, c.dy - h / 2 + lift), Offset(c.dx, c.dy + h / 2), line);
  }

  @override
  bool shouldRepaint(_PullInk o) => o.t != t || o.turn != turn || o.done != done || o.ink != ink;
}

/// The search field of a main page, plain so the glass under it shows.
class HeadSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const HeadSearch({super.key, required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: tr(hint),
          prefixIcon: const Icon(Sf.search_rounded),
          isDense: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
        ),
      );
}

/// A card of rows, each with a leading widget, a title, a line under it and something at its end.
class ListCard extends StatelessWidget {
  final List<Widget> rows;
  const ListCard(this.rows, {super.key});
  @override
  Widget build(BuildContext context) {
    final line = isDark(context) ? Colors.white10 : Colors.black12;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1) Divider(height: 1, indent: 18, endIndent: 18, color: line),
          ],
        ]),
      ),
    );
  }
}

/// One row of a [ListCard].
class RowTile extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const RowTile({super.key, this.leading, required this.title, this.sub, this.trailing, this.onTap, this.onLongPress});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 10, 12),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
              if (sub != null && sub!.isNotEmpty)
                Text(tr(sub!),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
          trailing ?? (onTap == null ? const SizedBox.shrink() : FwdIcon(color: softInk(context))),
        ]),
      ),
    );
  }
}

/// The room a main page leaves at its end so its last card clears the floating bar.
double barRoom(BuildContext c) => MediaQuery.of(c).padding.bottom + 24;


/// The way to the mushaf at the top of the main pages: an open book drawn in gold with an arrow
/// over it that runs from gold through black to white.
class ToMushafButton extends StatelessWidget {
  const ToMushafButton({super.key});
  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Tooltip(
      message: tr('المصحف'),
      child: Pulse(
        low: 0.9,
        child: Glass(
          radius: kTopH / 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => navRequest.value = kTabMushaf,
            child: SizedBox(width: kTopH, height: kTopH, child: CustomPaint(painter: _ToMushafPainter(rtl))),
          ),
        ),
      ),
    );
  }
}

class _ToMushafPainter extends CustomPainter {
  final bool rtl;
  _ToMushafPainter(this.rtl);
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 42;
    canvas.scale(k);
    const gold = Color(0xFFC29A3E);
    final page = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = gold;
    // the leaves of the open book, fanning from the spine
    for (var i = 0; i < 4; i++) {
      page.strokeWidth = i == 0 ? 1.7 : 1.1;
      for (final sd in [-1.0, 1.0]) {
        final p = Path()
          ..moveTo(21, 31 - i * 0.5)
          ..quadraticBezierTo(21 + sd * 6.5, 27.2 - i * 1.7, 21 + sd * (13.5 - i * 0.9), 29.4 - i * 2.1);
        canvas.drawPath(p, page);
      }
    }
    // the arrow over it: gold, then black, then white at its tail
    final tip = rtl ? 28.0 : 14.0, tail = rtl ? 14.0 : 28.0, back = rtl ? -1.0 : 1.0;
    final arrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2
      ..shader = LinearGradient(colors: const [gold, Color(0xFF14110C), Colors.white], stops: const [0, 0.55, 1])
          .createShader(Rect.fromPoints(Offset(tip, 14), Offset(tail, 14)));
    if (!rtl) {
      arrow.shader = LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: const [gold, Color(0xFF14110C), Colors.white], stops: const [0, 0.55, 1])
          .createShader(const Rect.fromLTRB(14, 10, 28, 18));
    } else {
      arrow.shader = LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: const [gold, Color(0xFF14110C), Colors.white], stops: const [0, 0.55, 1])
          .createShader(const Rect.fromLTRB(14, 10, 28, 18));
    }
    canvas.drawLine(Offset(tail, 14), Offset(tip, 14), arrow);
    canvas.drawPath(
        Path()
          ..moveTo(tip + back * 4, 10.4)
          ..lineTo(tip, 14)
          ..lineTo(tip + back * 4, 17.6),
        arrow);
  }

  @override
  bool shouldRepaint(covariant _ToMushafPainter old) => old.rtl != rtl;
}


/// One row of a long list laid as the rows of one white card, as the lists of the iPhone: the first row
/// takes the card's round top, the last its round bottom, with a fine line between rows.
class GroupRow extends StatelessWidget {
  final int index, count;
  final Widget child;
  const GroupRow({super.key, required this.index, required this.count, required this.child});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    const r = Radius.circular(22);
    final first = index == 0, last = index == count - 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, first ? 4 : 0, 16, last ? 12 : 0),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.vertical(top: first ? r : Radius.zero, bottom: last ? r : Radius.zero),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            child,
            if (!last) Divider(height: 1, indent: 18, endIndent: 18, color: dark ? Colors.white10 : Colors.black12),
          ]),
        ),
      ),
    );
  }
}

/// The search of a page: one pane of glass, as on every page of the app.
class GlassSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final EdgeInsetsGeometry padding;
  const GlassSearch({super.key, required this.hint, required this.onChanged, this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 8)});
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: SizedBox(height: 50, child: Glass(radius: 18, child: Center(child: HeadSearch(hint: hint, onChanged: onChanged)))),
      );
}
