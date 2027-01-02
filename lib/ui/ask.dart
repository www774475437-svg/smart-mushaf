import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import '../services/kalima.dart' show kKalimaOn;
import '../services/share.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/ask.dart';
import '../services/ask_ideas.dart';
import '../services/ask_teach.dart';
import '../services/ask_key.dart';
import '../services/ask_guide.dart' show kAskShotsBase;
import '../services/cloud.dart';
import '../services/lite.dart';
import '../services/notify.dart';
import '../services/settings.dart';
import 'ask_acts.dart';
import 'ask_key.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar_account.dart' show durarSignIn;
import 'glass_sheet.dart';
import 'majlis.dart' show agoText, askSure, askText;
import 'kalima.dart' show KalimaInTalk;
import 'mushaf_ayah.dart';
import 'page_route.dart';
import 'reader.dart';

/// The assistant wears the app's own brown in its small marks: it is a part of the app, not a guest in it.
const kAskTone = Color(0xFF82602E);

/// «تجريبي»: the small mark beside the assistant's name; a press says what that means.
class AskTrialChip extends StatelessWidget {
  const AskTrialChip({super.key});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showAskTrial(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: kAskTone.withValues(alpha: isDark(context) ? 0.30 : 0.13), borderRadius: BorderRadius.circular(10)),
          child: Text(tr('تجريبي'),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.5, color: isDark(context) ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone)),
        ),
      );
}

/// What «تجريبي» means, said plainly: it may err, it guides and gives no rulings.
void showAskTrial(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) {
      const points = [
        (Sf.info_outline_rounded, 'قد يخطئ', 'في الجواب، أو في مكان شيء من التطبيق. تحقّق مما يهمّك.'),
        (Sf.menu_book_rounded, 'يجيب من كتب التطبيق', 'ومن دليله، ويذكر الآية بموضعها، والتطبيق يعرضها من مصحفه.'),
        (Sf.school_rounded, 'للإرشاد لا للفتوى', 'في الأحكام ومسائل الخلاف ارجع إلى أهل العلم.'),
        (Sf.person_outline_rounded, 'محادثاتك في هاتفك وحده', 'تجدها في «محادثاتي»، وتثبّت منها وتمحو ما شئت.'),
      ];
      final soft = softInk(c);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SheetHeader(title: tr('مساعد تبيان'), sub: tr('نسخة تجريبية'), onClose: () => Navigator.pop(c)),
            const SizedBox(height: 4),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < points.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: Theme.of(c).colorScheme.outlineVariant.withValues(alpha: 0.4)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: kAskTone.withValues(alpha: isDark(c) ? 0.26 : 0.11), shape: BoxShape.circle),
                        child: Icon(points[i].$1, size: 20, color: isDark(c) ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr(points[i].$2), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
                          Text(tr(points[i].$3), style: TextStyle(fontSize: 13.5, height: 1.7, color: soft)),
                        ]),
                      ),
                    ]),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 14),
            SoftButton(label: tr('فهمت'), height: 50, onTap: () => Navigator.pop(c)),
          ]),
        ),
      );
    },
  );
}

/// The way in to the assistant on «تصفح»: its name with «تجريبي», a line about it, and a place that
/// looks like the place of writing. The developer may hide it from his box.
class AskCard extends StatefulWidget {
  const AskCard({super.key});
  @override
  State<AskCard> createState() => _AskCardState();
}

class _AskCardState extends State<AskCard> {
  @override
  void initState() {
    super.initState();
    AskStore.I.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AskStore.I, Cloud.I]),
        builder: (context, _) {
          final a = AskStore.I;
          if (a.hide && !Cloud.I.isDev) return const SizedBox.shrink();
          void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AskScreen()));
          final dark = isDark(context);
          final face = Theme.of(context).colorScheme.surface;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: SoftCard(
              color: face,
              radius: 22,
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              onTap: open,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const AskMark(size: 36),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.35))),
                        const SizedBox(width: 8),
                        const AskTrialChip(),
                      ]),
                      Text(tr('يدلّك على ما في التطبيق، ويجيبك من كتبه'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: softInk(context), height: 1.5)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 7),
                Container(
                  height: 36,
                  padding: const EdgeInsetsDirectional.fromSTEB(15, 0, 4, 0),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: dark ? 0.10 : 0.045),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(a.name.isEmpty ? tr('اكتب سؤالك…') : '${tr('بماذا أعينك يا')} ${a.name}؟', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: softInk(context)))),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dark ? const Color(0xFFF1EEE7) : const Color(0xFF1F1B14),
                      ),
                      child: Icon(Sf.arrow_upward_rounded, color: dark ? const Color(0xFF1F1B14) : Colors.white, size: 16),
                    ),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

/// «اسأل تبيان»: the talk with the assistant. [g]: the ayah it was opened from; [first]: a question
/// to send at once.
class AskScreen extends StatefulWidget {
  final int? g;
  final String? first;
  const AskScreen({super.key, this.g, this.first});
  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _c = TextEditingController();
  final _focus = FocusNode();
  AskStore get a => AskStore.I;
  late int? _g = widget.g;

  /// «محادثاتي» lies under the talk, at the side the page begins from: the talk is drawn aside by the
  /// finger (or by the three lines) and what was under it shows, the talk staying in sight at the edge
  /// as a card with round corners. 0: closed; 1: open.
  late final AnimationController _drawer = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  bool _open = false;

  bool _inSight() => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  // ---- the talk as it moves: the question just asked rises to the head of the page, and its answer is written
  // under it, downward, with nothing over it moving; what was said before lies above, a pull of the finger away
  ScrollController _sc = ScrollController(keepScrollOffset: false);
  final _mid = GlobalKey(), _turn = GlobalKey();
  final _keys = <AskMsg, GlobalKey>{};
  String _tId = '';
  int _tAt = 0;

  /// The first question of a talk rises from the place of writing; true for the one just asked.
  bool _rises = false;

  /// Called while the page is built, before it is laid out: a question newly asked in this talk is first set where
  /// the eye would find it, right after what was said before, and glides from there to the head of the page.
  void _follow(int at) {
    if (_tId != a.curId) {
      final old = _sc;
      _sc = ScrollController(keepScrollOffset: false);
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      _tId = a.curId;
      _tAt = at;
      _rises = DateTime.now().millisecondsSinceEpoch - at < 1500;
      _keys.clear();
      return;
    }
    if (at == _tAt) return;
    final had = _tAt;
    _tAt = at;
    final box = _turn.currentContext?.findRenderObject() as RenderBox?;
    if (had == 0 || at < had || !_sc.hasClients || box == null || !box.hasSize) {
      _rises = at > had;
      return;
    }
    _rises = false;
    _sc.position.correctPixels(_sc.offset - box.size.height - _pad);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _sc.hasClients) _sc.animateTo(0, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
    });
  }

  static const double _pad = 10;

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _inSight()) a.seen();
  }

  void _openDrawer() {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    _drawer.animateTo(1, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  void _closeDrawer() => _drawer.animateBack(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    a.looking.add(_inSight);
    WidgetsBinding.instance.addObserver(this);
    AskIdeas.load().then((_) => mounted ? setState(() => _startsAt = -1) : null);
    _c.addListener(_onTyped);
    a.load().then((_) {
      if (!mounted) return;
      final f = widget.first;
      final asks = f != null && f.trim().isNotEmpty;
      // a question sent while another is still being answered begins a talk of its own
      if (asks && a.busy) a.newTalk();
      a.seen();
      a.welcome();
      if (asks) _send(f);
    });
    // open is how far the talk has moved, not which way it last went: a closed list must take no
    // press meant for the talk's own buttons
    _drawer.addListener(() {
      final o = _drawer.value > 0.004;
      if (o != _open && mounted) setState(() => _open = o);
    });
  }

  @override
  void dispose() {
    a.looking.remove(_inSight);
    WidgetsBinding.instance.removeObserver(this);
    _drawer.dispose();
    _sc.dispose();
    // left while it was being written: it is there whole when he comes back
    if (a.writing != null) WidgetsBinding.instance.addPostFrameCallback((_) => a.wrote());
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _offered = false;

  /// The two ways in rise in their own small sheet, here in the page: no going to another place for them.
  Future<void> _signIn() async {
    await durarSignIn(context, line: tr('ادخل بحسابك ليجيبك المساعد الذكي.'));
    if (mounted) setState(() {});
  }

  /// «مفتاحك من Google»: what it is, and where it is put in.
  void _ownKey() {
    HapticFeedback.selectionClick();
    _focus.unfocus();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AskKeyScreen()));
  }

  /// The lines of a voice: speaking with the assistant works with his own key. With no key yet, its
  /// page is opened, which says what the key is and how it is made.
  void _voice() {
    if (!AskKey.I.on) return _ownKey();
    HapticFeedback.selectionClick();
    showDialog<void>(
      context: context,
      builder: (d) => GlassDialog(
        title: Text(tr('الاتصال الصوتي')),
        content: Text(tr('قريبًا إن شاء الله. مفتاحك مفعّل، وسيعمل به الاتصال حين ينزل.')),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('حسنًا')))],
      ),
    );
  }

  Future<void> _send([String? text]) async {
    final t = (text ?? _c.text).trim();
    if (t.isEmpty) return;
    // an answer is on its way: what he sends now waits its turn (his number for the teaching is never kept waiting)
    if (a.busy || a.writing != null) {
      if (AskTeach.I.hidesNext) return;
      if (a.waiting.length >= 5) {
        toast(context, tr('خمس رسائل تنتظر. انتظر حتى يُجاب بعضها.'));
        return;
      }
      _c.clear();
      HapticFeedback.selectionClick();
      a.queue(t);
      return;
    }
    // without an account the smart assistant does not answer: the first question of this opening offers
    // the way in, in its place. Put away, the question goes on to the app's guide as before.
    if (!Cloud.I.signedIn && !_offered && !(a.ownShown && AskKey.I.on)) {
      _offered = true;
      FocusManager.instance.primaryFocus?.unfocus();
      await _signIn();
      if (!mounted || a.busy) return;
    }
    _c.clear();
    // the keyboard goes down with the question, and the page is the answer's
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final g = _g;
    _g = null;
    a.wrote();
    a.send(t, g: g);
  }

  /// Ready questions, others each time the page opens and after each answer that names no ayah.
  List<String> _starts = const [];
  int _startsAt = -1;
  List<String> _ideas(int at) {
    if (_startsAt != at || _starts.isEmpty) {
      _startsAt = at;
      _starts = AskIdeas.fresh();
    }
    return _starts;
  }

  List<(String, int?)> _after = const [];
  int _afterAt = -1;

  static final _refs = RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]');

  /// What may be asked next, from the last answer: of the ayah it named.
  List<(String, int?)> _next() {
    final l = a.msgs;
    final wide = a.wide;
    if (l.isNotEmpty && !l.last.mine && l.last.own && wide != null) return [('أريد جوابًا أوسع', -7)];
    if (l.isEmpty || l.last.mine || l.last.own) return const [];
    final m = _refs.firstMatch(l.last.text);
    if (m == null) return const [];
    final data = QuranData.I;
    final s = int.parse(m.group(1)!), n = int.parse(m.group(2)!);
    if (s < 1 || s > 114 || n < 1 || n > data.surahCount[s]) return const [];
    final g = data.gOf(s, n);
    if (_afterAt != l.last.at) {
      _afterAt = l.last.at;
      _after = AskIdeas.after(g, said: [for (final m in l) if (m.mine) m.text], last: l.last.text);
    }
    return _after;
  }

  /// The ayah a line has over it already: a question on the same ayah as the one before does not show it
  /// again, nor does the answer under it.
  static int _over(List<AskMsg> l, int k) {
    for (var i = k - 1; i >= 0; i--) {
      if (l[i].mine) return l[i].g;
    }
    return -1;
  }

  static AskMsg? _askOf(List<AskMsg> l, int k) {
    if (l[k].mine) return null;
    for (var i = k - 1; i >= 0; i--) {
      if (l[i].mine) return l[i];
    }
    return null;
  }

  Widget _chips(bool fresh) {
    // while he teaches it nothing is offered: what he says next is his own
    if (AskTeach.I.on || AskTeach.I.hidesNext) return const SizedBox.shrink();
    List<(String, int?)> starts() => [for (final s in _ideas(a.msgs.isEmpty ? 0 : a.msgs.last.at)) (s, null as int?)];
    var list = fresh ? starts() : _next();
    // an answer that names no ayah leaves nothing to go on from: the questions to begin with are shown
    // again, so there is always something ready to press over the place of writing
    if (list.isEmpty) list = starts();
    if (list.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 3, 14, 5),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Pulse(
          low: 0.96,
          child: Glass(
            radius: 19,
            near: true,
            child: InkWell(
              onTap: () {
                if (list[i].$2 == -7) {
                  final w = a.wide;
                  if (w != null) a.send(w, deep: true);
                  return;
                }
                if (list[i].$2 != null) _g = list[i].$2;
                _send(tr(list[i].$1));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(widthFactor: 1, child: Text(tr(list[i].$1), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Something is written in the place of writing: while an answer is on its way the round button sends it to wait,
  /// and with nothing written it is the square that stops.
  bool _typed = false;
  void _onTyped() {
    final t = _c.text.trim().isNotEmpty;
    if (t != _typed && mounted) setState(() => _typed = t);
  }

  Widget _waiting(BuildContext context) {
    final soft = softInk(context);
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final l = a.waiting;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        for (final q in l)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Builder(
              builder: (ctx) => Material(
                color: cs.onSurface.withValues(alpha: dark ? 0.10 : 0.05),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () async {
                    final box = ctx.findRenderObject() as RenderBox;
                    final at = box.localToGlobal(Offset(box.size.width / 2, 0));
                    final long = q.length > 44 || q.contains('\n');
                    final pick = await showGlassMenu<int>(context, at, [
                      if (long) (0, tr('عرض الرسالة كاملة'), Sf.article_outlined),
                      (1, tr('أرسل الآن'), Sf.arrow_upward_rounded),
                      (2, tr('تعديل'), Sf.edit_outlined),
                      (3, tr('تراجع عن الإرسال'), Sf.close_rounded),
                    ]);
                    if (!mounted || pick == null) return;
                    final k = a.waiting.indexOf(q);
                    if (k < 0) return;
                    if (pick == 0) {
                      showDialog<void>(
                        context: this.context,
                        builder: (d) => GlassDialog(
                          content: SingleChildScrollView(child: SelectableText(q, style: const TextStyle(fontSize: 16, height: 1.8))),
                          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('حسنًا')))],
                        ),
                      );
                    } else if (pick == 1) {
                      a.sendNow(k);
                    } else if (pick == 2) {
                      final back = a.unqueue(k);
                      if (back != null) {
                        _c.text = back;
                        _c.selection = TextSelection.collapsed(offset: back.length);
                      }
                    } else {
                      a.unqueue(k);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Text(q.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, height: 1.5, color: cs.onSurface.withValues(alpha: 0.62))),
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, bottom: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(l.length == 1 ? tr('تنتظر دورها') : (l.length == 2 ? tr('رسالتان تنتظران') : '${ar(l.length)} ${tr('رسائل تنتظر')}'), style: TextStyle(fontSize: 12, color: soft)),
            Text('  •  ', style: TextStyle(fontSize: 12, color: soft)),
            InkWell(onTap: () => a.sendNow(0), child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(tr('أرسل الآن'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone)))),
          ]),
        ),
      ]),
    );
  }

  void _new() {
    HapticFeedback.selectionClick();
    a.newTalk();
    a.welcome();
    _g = null;
  }

  /// «محادثاتي»: his talks, shown beside the talk as the great assistants keep theirs.
  void _talks() => _open ? _closeDrawer() : _openDrawer();

  // a finger drawn down over the talk puts the keyboard away, as in any app of talks; begun on the line
  // he writes in, only a quick draw does, so that choosing words there is left alone
  Offset? _downAt;
  DateTime _downWhen = DateTime.now();
  final _line = GlobalKey();

  void _fingerDown(PointerDownEvent e) {
    _downAt = e.position;
    _downWhen = DateTime.now();
  }

  void _fingerMove(PointerMoveEvent e) {
    final at = _downAt;
    if (at == null || !_focus.hasFocus) return;
    final d = e.position - at;
    if (d.dy < 24 || d.dy < d.dx.abs() * 1.3) return;
    final box = _line.currentContext?.findRenderObject() as RenderBox?;
    final onLine = box != null && box.attached && (box.localToGlobal(Offset.zero) & box.size).contains(at);
    if (onLine && DateTime.now().difference(_downWhen).inMilliseconds > 280) return;
    _downAt = null;
    _focus.unfocus();
  }

  /// The face of a talk before its first question: a greeting in the middle of the page, large and
  /// calm, and a few questions to begin with under it.
  Widget _hero(BuildContext context) {
    final soft = softInk(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(a.name.isEmpty ? tr('السلام عليكم ورحمة الله') : '${tr('السلام عليكم يا')} ${a.name}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.45)),
          const SizedBox(height: 6),
          Text(tr(a.name.isEmpty ? 'أنا مساعد تبيان: أدلّك على ما في التطبيق، وأجيبك من كتبه. بماذا أناديك؟' : 'بماذا أعينك اليوم؟'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 1.7, fontWeight: FontWeight.w500, color: soft)),
        ]),
      ),
    );
  }

  /// The talk itself. The last question and its answer begin at the head of the page and go downward; all that was
  /// said before them is laid above, so that an answer being written moves nothing.
  Widget _talk(BuildContext context, List<AskMsg> l, String note) {
    final soft = softInk(context);
    final k0 = math.max(0, l.lastIndexWhere((m) => m.mine));
    _follow(l.isEmpty ? 0 : l[k0].at);
    Widget line(int k) => KeyedSubtree(
          key: _keys[l[k]] ??= GlobalKey(),
          child: _Bubble(l[k], ask: _askOf(l, k), over: _over(l, k), last: k == l.length - 1 && !a.busy, onRetry: a.retry, writing: identical(l[k], a.writing)),
        );
    final quiet = !a.busy && a.writing == null;
    final talk = LayoutBuilder(
      builder: (context, box) => CustomScrollView(
        key: ValueKey(a.curId),
        controller: _sc,
        center: _mid,
        physics: _KeepFoot(() => _kb),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            sliver: SliverList(delegate: SliverChildBuilderDelegate((_, i) => line(k0 - 1 - i), childCount: k0)),
          ),
          SliverPadding(
            key: _mid,
            padding: const EdgeInsets.fromLTRB(16, _pad, 16, 0),
            sliver: SliverToBoxAdapter(
              child: ConstrainedBox(
                // the page under a short answer stays empty, so that its question keeps the head of the page
                constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - _pad)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  Column(key: _turn, crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    for (var k = k0; k < l.length; k++)
                      if (k == k0)
                        _Rise(key: ValueKey('ask${l[k].at}'), from: _rises ? box.maxHeight * 0.55 : 0, child: line(k))
                      else
                        line(k),
                  ]),
                  if (a.busy) _Working(key: ValueKey('work${a.since}'), step: a.step, since: a.since, done: a.stepsDone),
                  // the word about the assistant comes last, when the answer is whole
                  AnimatedOpacity(
                    duration: Duration(milliseconds: quiet ? 320 : 0),
                    opacity: quiet ? 1 : 0,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 8),
                      child: Text(note, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
    // the small arrow, where the answer goes on under what is in sight
    return MoreBelow(bottom: 10, over: 64, toEnd: true, wait: 600, child: talk);
  }

  /// The keyboard is up.
  bool _kb = false;

  @override
  Widget build(BuildContext context) {
    _kb = MediaQuery.viewInsetsOf(context).bottom > 0;
    final soft = softInk(context);
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final sendFace = dark ? const Color(0xFFF1EEE7) : const Color(0xFF1F1B14);
    final w = MediaQuery.sizeOf(context).width;
    // the list takes most of the width, and the talk stays in sight beside it
    final dw = math.min(w * 0.86, 430.0);
    // the side the talk is drawn to: away from where the page begins
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final chat = ListenableBuilder(
      listenable: Listenable.merge([a, Cloud.I, AskKey.I]),
      builder: (context, _) {
        final l = a.msgs;
        // his own key from Google is in use: his questions are not counted out of the app's
        final mine = a.ownShown && AskKey.I.on;
        final ay = _g == null ? null : QuranData.I.ayahs[_g!];
        // nothing asked yet: the greeting stands in the middle instead of a lone line at the foot
        final fresh = !a.busy && !l.any((m) => m.mine);
        final note = mine
            ? '${tr('أسئلتك على مفتاحك')} • ${tr('مساعد تجريبي، وقد يخطئ')}'
            : a.left == null
                ? tr('مساعد تبيان تجريبي، وقد يخطئ. راجع أهل العلم في الأحكام.')
                : '${tr('بقي لك اليوم')} ${ar(a.left!)} • ${tr('مساعد تجريبي، وقد يخطئ')}';
        return Scaffold(
          appBar: GlassAppBar(
            title: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              const AskTrialChip(),
            ]),
            actions: [
              IconButton(tooltip: tr('محادثاتي'), icon: Stack(clipBehavior: Clip.none, children: [const Icon(Sf.menu_rounded), if (a.news) const PositionedDirectional(top: -2, end: -3, child: AskNew())]), onPressed: _talks),
              IconButton(tooltip: tr('محادثة جديدة'), icon: const Icon(Sf.edit_note_rounded), onPressed: fresh ? null : _new),
            ],
          ),
          body: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _fingerDown,
            onPointerMove: _fingerMove,
            child: SafeArea(
            child: Column(children: [
              Expanded(
                child: fresh
                    ? _hero(context)
                    : _talk(context, l, note),
              ),
              if (!Cloud.I.signedIn && !mine)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: SoftCard(
                    radius: 18,
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    onTap: _signIn,
                    child: Row(children: [
                      Icon(Sf.person_outline_rounded, color: kAskTone, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(tr('ادخل بحسابك ليجيبك المساعد الذكي؛ وبدونه يجيبك دليل التطبيق.'), style: const TextStyle(fontSize: 13, height: 1.6))),
                      const FwdIcon(size: 20),
                    ]),
                  ),
                ),
              if (ay != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                  child: Row(children: [
                    Icon(Sf.menu_book_rounded, size: 15, color: kAskTone),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${tr('سؤالك عن')} ${surahName(ay.s)}: ${ar(ay.a)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft))),
                  ]),
                ),
              // he is teaching it: said plainly, with the way out of it
              if (AskTeach.I.on)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                  child: SoftCard(
                    radius: 18,
                    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                    child: Row(children: [
                      Icon(Sf.edit_note_rounded, color: kAskTone, size: 22),
                      const SizedBox(width: 10),
                      Expanded(child: Text(tr('وضع التعليم مفتوح. قل: «قل كذا» بعد الجواب.'), style: const TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w700))),
                      TextButton(onPressed: a.teachOut, child: Text(tr('خروج'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    ]),
                  ),
                ),
              // ready questions over the place of writing: to begin with, or to go on from the last answer
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: a.busy || a.writing != null ? const SizedBox(width: double.infinity) : _chips(fresh),
              ),
              // what he sent while an answer is on its way: it waits here, and a press on it gives its choices
              if (a.waiting.isNotEmpty) _waiting(context),
              // the day's questions are spent: the way to more of them, with his own key
              if (a.ownShown && !mine && a.left == 0 && !a.busy)
                Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), child: OwnOffer(onTap: _ownKey)),
              // the place of writing: one wide pane with round ends, and the dark round button that sends
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                child: Container(
                  key: _line,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: cs.onSurface.withValues(alpha: dark ? 0.14 : 0.07)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.30 : 0.07), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _c,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 900,
                        textInputAction: TextInputAction.newline,
                        style: const TextStyle(fontSize: 17.5, height: 1.5, fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          hintText: tr('اسأل تبيان'),
                          counterText: '',
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                    // speaking with the assistant: the lines of a voice. Until his key is in, it leads to the key's page
                    if (a.ownShown) ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: tr('الاتصال الصوتي'),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _voice,
                          child: SizedBox(width: 44, height: 44, child: Center(child: VoiceLines(size: 22, color: cs.onSurface.withValues(alpha: 0.72)))),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    // it sends; and while an answer is on its way or being written, it is the square that stops it
                    _Round(
                      icon: (a.busy || a.writing != null) && !_typed ? Sf.stop_rounded : Sf.arrow_upward_rounded,
                      tip: tr((a.busy || a.writing != null) && !_typed ? 'أوقف' : 'أرسل'),
                      face: sendFace,
                      ink: dark ? const Color(0xFF1F1B14) : Colors.white,
                      onTap: (a.busy || a.writing != null) && !_typed
                          ? () {
                              HapticFeedback.selectionClick();
                              a.stop();
                            }
                          : _send,
                    ),
                  ]),
                ),
              ),
            ]),
          ),
          ),
        );
      },
    );
    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (did, _) {
        if (!did) _closeDrawer();
      },
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Stack(children: [
          // under the talk: his talks, built only while they show
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: dw,
            child: _open ? Material(type: MaterialType.transparency, child: AskTalksPane(onDone: _closeDrawer)) : const SizedBox.shrink(),
          ),
          // the talk itself: it moves aside as one card, its corners rounding as it goes
          AnimatedBuilder(
            animation: _drawer,
            child: RepaintBoundary(child: chat),
            builder: (context, child) {
              final t = _drawer.value;
              final r = BorderRadius.circular(40 * t);
              return Transform.translate(
                offset: Offset(sign * dw * t, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(borderRadius: r, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18 * t), blurRadius: 34, offset: const Offset(0, 6))]),
                  child: ClipRRect(borderRadius: r, clipBehavior: t == 0 ? Clip.none : Clip.antiAlias, child: child),
                ),
              );
            },
          ),
          // what shows of the talk while the list is open: a press on it brings the talk back
          PositionedDirectional(
            end: 0,
            top: 0,
            bottom: 0,
            width: w - dw,
            child: IgnorePointer(ignoring: !_open, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closeDrawer)),
          ),
          // the finger draws the talk aside and back, from anywhere but the two edges of the screen
          // (those stay the page's own way back); what lies under still takes its presses
          Positioned(
            left: 30,
            right: 30,
            top: MediaQuery.paddingOf(context).top + kToolbarHeight + 6,
            bottom: _open ? 0 : MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom + 150,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              onHorizontalDragUpdate: (d) => _drawer.value = (_drawer.value + sign * d.delta.dx / dw).clamp(0.0, 1.0),
              onHorizontalDragEnd: (d) {
                final v = sign * d.velocity.pixelsPerSecond.dx;
                final to = v.abs() > 320 ? (v > 0 ? 1.0 : 0.0) : (_drawer.value > 0.5 ? 1.0 : 0.0);
                final far = (to - _drawer.value).abs();
                final dur = Duration(milliseconds: (220 * far + 90).round());
                to == 0 ? _drawer.animateBack(0, duration: dur, curve: Curves.easeOutCubic) : _drawer.animateTo(1, duration: dur, curve: Curves.easeOutCubic);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// The mark of «اسأل تبيان» on its card: a square in the assistant's own graded colour, glassy at its
/// top, with one clean bubble of speech drawn on it and three dots in the bubble, as of one writing.
class AskMark extends StatelessWidget {
  final double size;
  const AskMark({super.key, this.size = 46});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.31),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            // the dark of the app's chief button
            colors: const [Color(0xFF4A4136), Color(0xFF1F1B14)],
          ),
        ),
        child: CustomPaint(painter: _AskMarkPaint()),
      );
}

class _AskMarkPaint extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    // a soft light across the top half
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.07, w * 0.06, w * 0.86, w * 0.40), Radius.circular(w * 0.26)),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.20), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromLTWH(0, 0, w, w * 0.46)),
    );
    // the bubble, with its small tail at the lower corner
    final b = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, w * 0.25, w * 0.60, w * 0.41), Radius.circular(w * 0.165));
    final tail = Path()
      ..moveTo(w * 0.30, w * 0.60)
      ..quadraticBezierTo(w * 0.29, w * 0.74, w * 0.21, w * 0.79)
      ..quadraticBezierTo(w * 0.37, w * 0.78, w * 0.46, w * 0.655)
      ..close();
    final face = Paint()..color = Colors.white.withValues(alpha: 0.96);
    canvas.drawShadow(Path()..addRRect(b), Colors.black.withValues(alpha: 0.35), w * 0.035, false);
    canvas.drawPath(tail, face);
    canvas.drawRRect(b, face);
    // three dots, fading as they go
    for (var k = 0; k < 3; k++) {
      canvas.drawCircle(Offset(w * (0.375 + 0.125 * k), w * 0.455), w * 0.041, Paint()..color = kAskTone.withValues(alpha: 1 - 0.27 * k));
    }
  }

  @override
  bool shouldRepaint(_AskMarkPaint o) => false;
}

/// A question and its answer on one page, to be sent as a picture or as text.
class AskShareScreen extends StatefulWidget {
  final AskMsg? ask;
  final AskMsg answer;
  final String plain;
  const AskShareScreen({super.key, required this.ask, required this.answer, required this.plain});
  @override
  State<AskShareScreen> createState() => _AskShareScreenState();
}

class _AskShareScreenState extends State<AskShareScreen> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _picture() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      // a long answer is drawn less finely, so the picture is not too great to send
      final img = await b.toImage(pixelRatio: math.min(3, 9000 / b.size.height));
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      await Share.shareXFiles([XFile.fromData(d!.buffer.asUint8List(), mimeType: 'image/png', name: 'tibyan.png')], text: 'https://tibyanalquran.com');
    } catch (_) {
      if (mounted) toast(context, tr('تعذّرت المشاركة'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.ask;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مشاركة الجواب'))),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: RepaintBoundary(
                key: _key,
                child: Theme(data: ThemeData(brightness: Brightness.light, fontFamily: 'Tajawal', colorScheme: const ColorScheme.light(onSurface: Color(0xFF1F1B14), surface: Colors.white)), child: AskPaper(ask: q, answer: widget.answer)),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 6, 16, barRoom(context) + 10),
          child: Row(children: [
            Expanded(flex: 3, child: SoftButton(label: tr(_busy ? 'لحظة…' : 'شاركه صورة'), icon: Sf.image_outlined, onTap: _busy ? null : _picture)),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: SoftButton(label: tr('نصًّا'), icon: Sf.article_outlined, soft: true, onTap: () => Share.share('${q == null ? '' : '${q.text}\n\n'}${widget.plain}\n\n— تبيان القرآن\nhttps://tibyanalquran.com'))),
          ]),
        ),
      ]),
    );
  }
}

/// The page itself: the app's name, the question, the ayah, the answer, and where it is from.
class AskPaper extends StatelessWidget {
  final AskMsg? ask;
  final AskMsg answer;
  const AskPaper({super.key, required this.ask, required this.answer});
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF1F1B14);
    final q = ask;
    final has = q != null && q.g >= 0 && q.g < QuranData.I.ayahs.length;
    return Material(
      color: const Color(0xFFFBF8F1),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/images/logo.png', width: 34, height: 34)),
            const SizedBox(width: 10),
            const Expanded(child: Text('تبيان القرآن', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink))),
            const Text('اسأل تبيان', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: kAskTone)),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: Color(0x33826030))),
          if (has) ...[
            MushafAyah(q.g, size: 21, ink: ink, dark: false),
            Text(QuranData.I.ayahs[q.g].ref, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: kAskTone, height: 1.8)),
            const SizedBox(height: 10),
          ],
          if (q != null) ...[
            Text(q.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.7, color: ink)),
            const SizedBox(height: 8),
          ],
          _Written(answer.text),
          const Padding(padding: EdgeInsets.only(top: 16, bottom: 10), child: Divider(height: 1, color: Color(0x33826030))),
          const Text('tibyanalquran.com', textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: kAskTone)),
        ]),
      ),
    );
  }
}

/// A small yellow mark: an answer he has not seen yet.
class AskNew extends StatelessWidget {
  const AskNew({super.key});
  @override
  Widget build(BuildContext context) => Container(width: 9, height: 9, decoration: const BoxDecoration(color: Color(0xFFF5B400), shape: BoxShape.circle));
}

/// An ayah in the talk, in the mushaf's own letters; a press opens it in the mushaf and lights it there.
class _AskAyah extends StatelessWidget {
  final int g;
  const _AskAyah(this.g);
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final soft = softInk(context);
    return Material(
      color: kAskTone.withValues(alpha: dark ? 0.18 : 0.07),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => MushafScreen.open(context, QuranData.I.ayahs[g].page, flashG: g),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MushafAyah(g, size: 20, ink: Theme.of(context).colorScheme.onSurface, dark: dark),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text(QuranData.I.ayahs[g].ref, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone))),
              Text(tr('افتح في المصحف'), style: TextStyle(fontSize: 11.5, color: soft)),
              FwdIcon(size: 16, color: soft),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Opens «اسأل تبيان» on one of his talks, from wherever he is in the app.
Future<void> openAsk(String id) async {
  final a = AskStore.I;
  await a.load();
  a.openTalk(id);
  if (a.looking.any((f) => f())) return;
  BarRoutes.navKey.currentState?.push(MaterialPageRoute(builder: (_) => const AskScreen()));
}

/// Answers that come while he is elsewhere are told of, and a press on the word opens their talk.
void wireAsk() {
  Notify.onAsk = openAsk;
  AskStore.I.onAway = (t, text) {
    final o = BarRoutes.navKey.currentState?.overlay;
    if (o != null) _askNotice(o, t.id, text);
  };
}

OverlayEntry? _noticeEntry;

void _askNotice(OverlayState o, String id, String text) {
  _noticeEntry?.remove();
  final plain = text
      .replaceAllMapped(RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]'), (x) {
        final s = int.parse(x.group(1)!);
        return s >= 1 && s <= 114 ? '${surahName(s)}: ${x.group(2)}' : '';
      })
      .replaceAll('**', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  late final OverlayEntry e;
  void close() {
    if (_noticeEntry != e) return;
    e.remove();
    _noticeEntry = null;
  }

  e = OverlayEntry(builder: (_) => AskNotice(text: plain, onClose: close, onOpen: () {
        close();
        openAsk(id);
      }));
  _noticeEntry = e;
  o.insert(e);
}

/// The word that an answer came, at the top of the page he is on: its beginning, cut. It is pressed to
/// open the talk, pushed up to send it away, and leaves by itself after a while.
class AskNotice extends StatefulWidget {
  final String text;
  final VoidCallback onOpen, onClose;
  const AskNotice({super.key, required this.text, required this.onOpen, required this.onClose});
  @override
  State<AskNotice> createState() => _AskNoticeState();
}

class _AskNoticeState extends State<AskNotice> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 320))..forward();
  late final Timer _t = Timer(const Duration(seconds: 7), _leave);

  @override
  void initState() {
    super.initState();
    _t.isActive;
    HapticFeedback.lightImpact();
  }

  Future<void> _leave() async {
    _t.cancel();
    if (!mounted) return;
    await _a.reverse();
    if (mounted) widget.onClose();
  }

  @override
  void dispose() {
    _t.cancel();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
        top: MediaQuery.paddingOf(context).top + 6,
        left: 12,
        right: 12,
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, child) {
            final v = Curves.easeOutCubic.transform(_a.value);
            return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, -40 * (1 - v)), child: child));
          },
          child: Material(
            type: MaterialType.transparency,
            child: GestureDetector(
              onTap: widget.onOpen,
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) < -60) _leave();
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.97),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark(context) ? 0.5 : 0.16), blurRadius: 24, offset: const Offset(0, 8))],
                ),
                padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
                child: Row(children: [
                  const AskMark(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(tr('أجابك تبيان'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.5)),
                      Text(widget.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.55, color: softInk(context))),
                    ]),
                  ),
                  const SizedBox(width: 6),
                  const FwdIcon(size: 18),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// A round button of the place of writing.
class _Round extends StatelessWidget {
  final IconData icon;
  final String tip;
  final Color face, ink;
  final VoidCallback? onTap;
  const _Round({required this.icon, required this.tip, required this.face, required this.ink, this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Material(
          color: face,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, color: ink, size: 22)),
          ),
        ),
      );
}

/// «محادثاتي»: the page of his talks with the assistant, kept on the phone. Those he pinned stand
/// first under «المثبّتة», the rest under «الأخيرة», the newest first; a search looks through their
/// names and what was said in them; the dark round button at the foot begins a new talk. A long press
/// on a talk (or its three dots) pins it, names it, or deletes it.
class AskTalksPane extends StatefulWidget {
  /// A talk was chosen or begun: the list gives way to it.
  final VoidCallback onDone;
  const AskTalksPane({super.key, required this.onDone});
  @override
  State<AskTalksPane> createState() => _AskTalksPaneState();
}

class _AskTalksPaneState extends State<AskTalksPane> {
  AskStore get a => AskStore.I;
  bool _search = false, _pinOpen = true;
  String _q = '';

  void _open(AskTalk t) {
    a.openTalk(t.id);
    widget.onDone();
  }

  void _new() {
    HapticFeedback.selectionClick();
    a.newTalk();
    a.welcome();
    widget.onDone();
  }

  /// What can be done with a talk: a small window of glass that opens out of what was pressed, as the
  /// app's other choices do, not a sheet from the bottom.
  Future<void> _more(AskTalk t, BuildContext at) async {
    final box = at.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final v = await showGlassPick<String>(context, box.localToGlobal(Offset.zero) & box.size, [
      ('pin', tr(t.pin ? 'أزل التثبيت' : 'ثبّتها في الأعلى')),
      ('name', tr('غيّر اسمها')),
      ('del', tr('احذفها')),
    ], '');
    if (v == null || !mounted) return;
    if (v == 'pin') {
      a.pinTalk(t.id, !t.pin);
    } else if (v == 'name') {
      final n = await askText(context, 'اسم المحادثة', initial: t.title);
      if (n != null) a.renameTalk(t.id, n);
    } else if (v == 'del') {
      if (!await askSure(context, 'حذف هذه المحادثة؟', body: 'تُمحى من هاتفك ولا تعود.', ok: 'احذف')) return;
      a.removeTalk(t.id);
      if (a.msgs.isEmpty) a.welcome();
    }
  }

  Widget _head(String t, {bool? open, VoidCallback? onTap}) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 8, 8),
          child: Row(children: [
            Expanded(child: Text(tr(t), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: softInk(context)))),
            if (open != null) Icon(open ? Sf.keyboard_arrow_up_rounded : Sf.keyboard_arrow_down_rounded, size: 20, color: softInk(context)),
          ]),
        ),
      );

  // where each talk's «المزيد» stands, so its choices open out of it
  final _dots = <String, GlobalKey>{};

  Widget _row(AskTalk t, {bool mark = false}) {
    final on = t.id == a.curId;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: on ? cs.onSurface.withValues(alpha: isDark(context) ? 0.10 : 0.06) : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(t),
          onLongPress: () => _more(t, _dots[t.id]?.currentContext ?? context),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 2, 5),
            child: Row(children: [
              if (mark) ...[Icon(Sf.forum_outlined, size: 21, color: cs.onSurface.withValues(alpha: 0.75)), const SizedBox(width: 12)],
              Expanded(
                child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16.5, fontWeight: on ? FontWeight.w800 : FontWeight.w500, height: 1.6)),
              ),
              if (t.busy) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.8, color: softInk(context))) else if (t.fresh) const AskNew(),
              Builder(builder: (bc) => IconButton(key: _dots.putIfAbsent(t.id, () => GlobalKey()), tooltip: tr('المزيد'), icon: Icon(Sf.more_horiz_rounded, size: 20, color: softInk(context)), onPressed: () => _more(t, bc))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = dark ? const Color(0xFFF1EEE7) : const Color(0xFF1F1B14);
    return SafeArea(
      child: ListenableBuilder(
        listenable: a,
        builder: (context, _) {
          final n = normalizeAr(_q.trim());
          bool has(AskTalk t) => n.isEmpty || normalizeAr(t.title).contains(n) || t.msgs.any((m) => normalizeAr(m.text).contains(n));
          final pins = [for (final t in a.pinned) if (has(t)) t];
          final rest = [for (final t in a.recent) if (has(t)) t];
          return Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 110),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 0, 6),
                  child: Row(children: [
                    Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.4))),
                    const SizedBox(width: 10),
                    const AskTrialChip(),
                    const Spacer(),
                    GlassCircle(
                      _search ? Sf.close_rounded : Sf.search_rounded,
                      size: 44,
                      tip: tr('بحث'),
                      onTap: () => setState(() {
                        _search = !_search;
                        if (!_search) _q = '';
                      }),
                    ),
                  ]),
                ),
                if (_search)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
                    child: TextField(
                      autofocus: true,
                      onChanged: (v) => setState(() => _q = v),
                      decoration: InputDecoration(
                        hintText: tr('ابحث في محادثاتك'),
                        prefixIcon: const Icon(Sf.search_rounded),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                if (pins.isNotEmpty) ...[
                  _head('المثبّتة', open: _pinOpen, onTap: () => setState(() => _pinOpen = !_pinOpen)),
                  if (_pinOpen)
                    for (final t in pins) _row(t, mark: true),
                ],
                if (rest.isNotEmpty) ...[
                  _head('الأخيرة'),
                  for (final t in rest) _row(t),
                ],
                if (pins.isEmpty && rest.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 70, 24, 0),
                    child: Column(children: [
                      Icon(Sf.forum_outlined, size: 40, color: softInk(context).withValues(alpha: 0.7)),
                      const SizedBox(height: 14),
                      Text(tr(n.isEmpty ? 'لا محادثات بعد. اسأل سؤالك الأول، ويبقى هنا لتعود إليه.' : 'لا محادثة فيها هذه الكلمة.'),
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.8, color: softInk(context))),
                    ]),
                  ),
                if (pins.isNotEmpty || rest.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Text(tr('تبقى محادثاتك في هاتفك وحده'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: softInk(context))),
                  ),
              ],
            ),
            // a new talk: the dark round button at the foot, as in the great assistants
            PositionedDirectional(
              end: 20,
              bottom: 22,
              child: Tooltip(
                message: tr('محادثة جديدة'),
                child: Material(
                  color: face,
                  shape: const CircleBorder(),
                  elevation: 6,
                  shadowColor: Colors.black.withValues(alpha: 0.35),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _new,
                    child: SizedBox(width: 60, height: 60, child: Icon(Sf.edit_note_rounded, size: 27, color: dark ? const Color(0xFF1F1B14) : Colors.white)),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// One line of the talk. His own stands in a soft pane at the start side; the assistant's is written
/// on the page itself with no pane round it, as in the great assistants, with the ayahs it names shown
/// from the mushaf, and under it the small ways to copy it, share it, or ask again.
class _Bubble extends StatelessWidget {
  final AskMsg m;
  final bool last;
  final VoidCallback? onRetry;
  final int over;

  /// The question this line answers.
  final AskMsg? ask;

  /// It is being written now, before his eyes.
  final bool writing;
  const _Bubble(this.m, {this.last = false, this.onRetry, this.over = -1, this.ask, this.writing = false});

  static final _ref = RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]');

  /// The ayahs an answer names, in the order they come, each once.
  List<int> _ayahs() {
    final q = QuranData.I;
    final out = <int>[];
    for (final x in _ref.allMatches(m.text)) {
      final s = int.parse(x.group(1)!), a = int.parse(x.group(2)!);
      if (s < 1 || s > 114 || a < 1 || a > q.surahCount[s]) continue;
      final g = q.gOf(s, a);
      if (!out.contains(g)) out.add(g);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final soft = softInk(context);
    if (m.mine) {
      final said = Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.80),
          margin: EdgeInsets.only(top: m.g >= 0 && m.g != over ? 8 : 14, bottom: 6),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: dark ? 0.12 : 0.065), borderRadius: BorderRadius.circular(22)),
          child: Text(m.text, style: const TextStyle(fontSize: 17.5, height: 1.65, fontWeight: FontWeight.w500)),
        ),
      );
      if (m.g < 0 || m.g == over || m.g >= QuranData.I.ayahs.length) return said;
      // the ayah he asks of stands over his question
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [_AskAyah(m.g), said]),
      );
    }
    final gs = _ayahs();
    final plain = m.text.replaceAllMapped(_ref, (x) {
      final s = int.parse(x.group(1)!);
      return s >= 1 && s <= 114 ? '(${surahName(s)}: ${x.group(2)})' : '';
    }).replaceAll('**', '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
      child: _Written(m.text, on: writing, done: AskStore.I.wrote, after: [
        if (m.pic.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _Shot(m.pic)),
        if (m.k > 0 && kKalimaOn) KalimaInTalk(m.k),
        if (m.act.isNotEmpty) AskActs(m.act),
        for (final g in gs.where((g) => g != over).take(3))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _AskAyah(g),
          ),
        // «لم أفهم، أرني»: under the answer to a question about a place in the app
        if (last && AskStore.I.shotNow != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
              color: kAskTone.withValues(alpha: dark ? 0.24 : 0.10),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  HapticFeedback.selectionClick();
                  AskStore.I.showMe();
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 14, 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Sf.image_outlined, size: 18, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone),
                    const SizedBox(width: 8),
                    Text(tr('لم أفهم، أرني صورة'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone)),
                  ]),
                ),
              ),
            ),
          ),
        if (!m.own)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (!m.own) ...[
                _Small(Sf.copy_rounded, tr('نسخ'), () {
                  Clipboard.setData(ClipboardData(text: plain));
                  toast(context, tr('نُسخ الجواب'));
                }),
                _Small(Sf.ios_share_rounded, tr('مشاركة'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AskShareScreen(ask: ask, answer: m, plain: plain)))),
                _Small(m.vote > 0 ? Sf.thumb_up_alt_rounded : Sf.thumb_up_alt_outlined, tr('جواب نافع'), () => AskStore.I.vote(m, 1), on: m.vote > 0),
                _Small(m.vote < 0 ? Sf.thumb_up_alt_rounded : Sf.thumb_up_alt_outlined, tr('جواب غير نافع'), () => AskStore.I.vote(m, -1), on: m.vote < 0, down: true),
              ],
            ]),
          ),
      ]),
    );
  }
}

/// A picture of one of the app's pages, shown in the talk as a small phone; a press opens it large.
/// It is brought from the app's store when asked for, so the app itself grows by nothing.
class _Shot extends StatelessWidget {
  final String name;
  const _Shot(this.name);

  Widget _pic(BuildContext context, {BoxFit fit = BoxFit.cover}) => Image.network(
        '$kAskShotsBase$name.jpg',
        fit: fit,
        loadingBuilder: (c, child, p) => p == null ? child : const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
        errorBuilder: (c, _, __) => Center(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(tr('تعذّر جلب الصورة. تأكد من الإنترنت.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: softInk(c))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => Scaffold(
                appBar: GlassAppBar(),
                body: SafeArea(child: Center(child: InteractiveViewer(maxScale: 4, child: _pic(context, fit: BoxFit.contain)))),
              ))),
      child: Container(
        width: 264,
        height: 264 * 1350 / 1080,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cs.onSurface.withValues(alpha: 0.10), width: 1),
          boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: _pic(context),
      ),
    );
  }
}

class _Small extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;

  /// Chosen (a liked answer), and turned over (the thumb that points down).
  final bool on, down;
  const _Small(this.icon, this.tip, this.onTap, {this.on = false, this.down = false});
  @override
  Widget build(BuildContext context) {
    final i = Icon(icon, color: on ? Theme.of(context).colorScheme.onSurface : softInk(context));
    return IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
      padding: EdgeInsets.zero,
      iconSize: 19,
      onPressed: onTap,
      icon: down ? Transform.flip(flipY: true, child: i) : i,
    );
  }
}

/// An answer's words, set in order: its paragraphs, its points each on a line with a dot, what it
/// marks strong written strong, and an ayah it names written as its place (a press opens the mushaf).
class _AskText {
  static final _mark = RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]|\*\*(.+?)\*\*');

  static List<TextSpan> _spans(BuildContext context, String line, {bool press = true}) {
    final out = <TextSpan>[];
    var at = 0;
    final tone = isDark(context) ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
    for (final x in _mark.allMatches(line)) {
      if (x.start > at) out.add(TextSpan(text: line.substring(at, x.start)));
      if (x.group(3) != null) {
        out.add(TextSpan(text: x.group(3), style: const TextStyle(fontWeight: FontWeight.w800)));
      } else {
        final s = int.parse(x.group(1)!), a = int.parse(x.group(2)!);
        final q = QuranData.I;
        if (s >= 1 && s <= 114 && a >= 1 && a <= q.surahCount[s]) {
          final g = q.gOf(s, a);
          out.add(TextSpan(
            text: '${surahName(s)}: ${ar(a)}',
            style: TextStyle(fontWeight: FontWeight.w800, color: tone),
            recognizer: press ? (TapGestureRecognizer()..onTap = () => MushafScreen.open(context, q.ayahs[g].page, flashG: g)) : null,
          ));
        }
      }
      at = x.end;
    }
    if (at < line.length) out.add(TextSpan(text: line.substring(at)));
    return out;
  }

  static TextStyle style(BuildContext context) =>
      TextStyle(fontSize: 17.5, height: 1.75, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface, fontFamily: DefaultTextStyle.of(context).style.fontFamily);

  /// The lines of an answer: its words, whether it is a point of a list, and whether a small room stands over it.
  static List<(String, bool, bool)> lines(String text) {
    final out = <(String, bool, bool)>[];
    var room = false;
    for (final raw in text.split('\n')) {
      final t = raw.trim();
      if (t.isEmpty) {
        room = out.isNotEmpty;
        continue;
      }
      final point = t.startsWith('- ') || t.startsWith('• ') || t.startsWith('* ');
      out.add((point ? t.substring(2) : t.replaceFirst(RegExp(r'^#+\s*'), ''), point, room));
      room = false;
    }
    return out;
  }

  static final _word = RegExp(r'\S+\s*|\s+');

  /// How many words of a line come one after another.
  static int count(BuildContext context, String line) {
    var n = 0;
    for (final x in _spans(context, line, press: false)) {
      n += _word.allMatches(x.text ?? '').length;
    }
    return n;
  }

  /// How many words are still growing out of faintness behind the last one written.
  static const int trail = 10;

  /// One line. [head]: how many of its words have begun to show; null: all of it is there.
  static Widget line(BuildContext context, (String, bool, bool) l, {double? head}) {
    final st = style(context);
    double of(int w) => head == null ? 1 : ((head - w) / trail).clamp(0.0, 1.0);
    var spans = _spans(context, l.$1, press: head == null);
    if (head != null) {
      final out = <TextSpan>[];
      var w = 0;
      for (final x in spans) {
        final base = x.style?.color ?? st.color!;
        TextSpan bit(String t, double v) => TextSpan(text: t, style: (x.style ?? const TextStyle()).copyWith(color: base.withValues(alpha: base.a * v)));
        // the words already there go as one, and those not begun yet keep their place unseen, so no line moves
        final b = StringBuffer();
        var now = -1.0;
        for (final m in _word.allMatches(x.text ?? '')) {
          final v = of(w++);
          if (v != now && b.isNotEmpty) {
            out.add(bit(b.toString(), now));
            b.clear();
          }
          now = v;
          b.write(m.group(0));
        }
        if (b.isNotEmpty) out.add(bit(b.toString(), now));
      }
      spans = out;
    }
    final rich = Text.rich(TextSpan(style: st, children: spans));
    final row = l.$2
        ? Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 12.5, end: 9),
                child: Container(width: 6, height: 6, decoration: BoxDecoration(color: kAskTone.withValues(alpha: of(0)), shape: BoxShape.circle)),
              ),
              Expanded(child: rich),
            ]),
          )
        : rich;
    return l.$3 ? Padding(padding: const EdgeInsets.only(top: 6), child: row) : row;
  }
}

/// An answer: its words, then what goes with it (a picture, the ayahs, the small buttons). While it is being
/// written the words come one after another, each growing out of faintness, and what goes with it follows them, one
/// thing after another; nothing already written moves.
class _Written extends StatefulWidget {
  final String text;
  final bool on;
  final List<Widget> after;
  final VoidCallback? done;
  const _Written(this.text, {this.on = false, this.after = const [], this.done});
  @override
  State<_Written> createState() => _WrittenState();
}

class _WrittenState extends State<_Written> with SingleTickerProviderStateMixin {
  AnimationController? _a;
  List<(String, bool, bool)> _lines = const [];
  List<int> _from = const [];
  final _whole = <int, Widget>{};
  int _words = 0;
  double _pace = 30;

  /// When the words are all there, in seconds; and how long until the next of what goes with them.
  double get _textEnd => (_words + _AskText.trail) / _pace;
  static const double _gap = 0.24, _grow = 0.34;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the light or the dark, the size of the letters: what was kept is made anew
    _whole.clear();
    _measure();
    if (widget.on && _a == null) _begin();
  }

  void _measure() {
    _lines = _AskText.lines(widget.text);
    var n = 0;
    _from = [
      for (final l in _lines) (() {
        final at = n;
        n += _AskText.count(context, l.$1);
        return at;
      })(),
    ];
    _words = n;
    // a short answer comes at the pace of a quick reader; a long one no slower than seven seconds in all
    _pace = math.max(30, n / 7);
  }

  void _begin() {
    final all = _textEnd + widget.after.length * _gap + _grow;
    _a = AnimationController(vsync: this, duration: Duration(milliseconds: (all * 1000).round()))
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.done?.call();
      })
      ..forward();
  }

  // a weak phone draws the coming words fewer times in a second
  int _drawn = -1;
  void _tick() {
    final k = (_now * (Lite.on.value ? 20 : 60)).floor();
    if (k == _drawn && !(_a?.isCompleted ?? true)) return;
    _drawn = k;
    setState(() {});
  }

  double get _now => _a == null ? double.infinity : _a!.value * _a!.duration!.inMilliseconds / 1000;

  @override
  void didUpdateWidget(covariant _Written old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _whole.clear();
      _measure();
    }
    // he asked for all of it at once
    if (old.on && !widget.on && _a != null && !_a!.isCompleted) _a!.value = 1;
  }

  @override
  void dispose() {
    _a?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final going = _a != null && !_a!.isCompleted;
    final t = going ? _now : double.infinity;
    final head = t * _pace;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (final (i, l) in _lines.indexed)
        if (!going || head >= (i + 1 < _from.length ? _from[i + 1] : _words) + _AskText.trail)
          _whole[i] ??= _AskText.line(context, l)
        else if (head > _from[i])
          _AskText.line(context, l, head: head - _from[i]),
      for (final (i, w) in widget.after.indexed)
        if (!going || t > _textEnd + i * _gap)
          _Come(
            key: ValueKey('after$i'),
            v: going ? Curves.easeOutCubic.transform(((t - _textEnd - i * _gap) / _grow).clamp(0.0, 1.0)) : 1,
            child: w,
          ),
    ]);
  }
}

/// What comes with an answer rises a little out of faintness into its place.
class _Come extends StatelessWidget {
  final double v;
  final Widget child;
  const _Come({super.key, required this.v, required this.child});
  @override
  Widget build(BuildContext context) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child));
}

/// The first question of a talk rises from the place of writing to the head of the page.
class _Rise extends StatelessWidget {
  final double from;
  final Widget child;
  const _Rise({super.key, required this.from, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: from > 0 ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (_, v, w) => Opacity(opacity: (0.35 + v * 0.65).clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, from * (1 - v)), child: w)),
        child: child,
      );
}

/// The foot of the talk stays in sight when the keyboard comes up under it.
class _KeepFoot extends ScrollPhysics {
  final bool Function() up;
  const _KeepFoot(this.up, {super.parent});
  @override
  _KeepFoot applyTo(ScrollPhysics? ancestor) => _KeepFoot(up, parent: buildParent(ancestor));
  @override
  double adjustPositionForNewDimensions({required ScrollMetrics oldPosition, required ScrollMetrics newPosition, required bool isScrolling, required double velocity}) {
    if (up() && !isScrolling && newPosition.viewportDimension < oldPosition.viewportDimension && (oldPosition.maxScrollExtent - oldPosition.pixels).abs() < 2) return newPosition.maxScrollExtent;
    return super.adjustPositionForNewDimensions(oldPosition: oldPosition, newPosition: newPosition, isScrolling: isScrolling, velocity: velocity);
  }
}

/// What is being done for the answer on its way, as the great assistants show it (asked 2027-01-01, by a film of
/// one): three small dots that move about and fall into line, the step's words with a light passing over them, and
/// how long it has been. A press opens the steps already done over it, each in its own small line.
class _Working extends StatefulWidget {
  final String step;
  final int since;
  final List<String> done;
  const _Working({super.key, required this.step, required this.since, this.done = const []});
  @override
  State<_Working> createState() => _WorkingState();
}

class _WorkingState extends State<_Working> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  Timer? _t;
  int _secs = 0;
  bool _in = false, _open = false;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final s = (DateTime.now().millisecondsSinceEpoch - widget.since) ~/ 1000;
      if (mounted && (s != _secs || !_in)) {
        setState(() {
          _secs = s;
          _in = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _a.dispose();
    super.dispose();
  }

  String get _time => _secs < 60 ? '${ar(_secs)} ${tr('ث')}' : '${ar(_secs ~/ 60)} ${tr('د')} ${ar(_secs % 60)} ${tr('ث')}';

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final dark = isDark(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    final tone = dark ? Color.lerp(kAskTone, Colors.white, 0.35)! : kAskTone;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final st = TextStyle(fontSize: 15, height: 1.6, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.74));
    final done = [for (final d in widget.done) if (d.isNotEmpty && d != widget.step) d];
    final line = Row(children: [
      RepaintBoundary(child: SizedBox(width: 26, height: 20, child: CustomPaint(painter: _Dots(_a, tone)))),
      const SizedBox(width: 8),
      Flexible(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          layoutBuilder: (cur, prev) => Stack(alignment: AlignmentDirectional.centerStart, children: [...prev, if (cur != null) cur]),
          // a light passes over the words, from where the line begins to where it ends
          child: RepaintBoundary(
            key: ValueKey(widget.step),
            child: AnimatedBuilder(
              animation: _a,
              builder: (_, child) {
                final p = (_a.value * 2) % 1.0, x = rtl ? 1.6 - p * 3.2 : -1.6 + p * 3.2;
                return ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => LinearGradient(
                    begin: Alignment(x - 0.7, 0),
                    end: Alignment(x + 0.7, 0),
                    colors: [ink.withValues(alpha: 0.74), ink.withValues(alpha: 0.26), ink.withValues(alpha: 0.74)],
                  ).createShader(r),
                  child: child,
                );
              },
              child: Text(widget.step, maxLines: 1, overflow: TextOverflow.ellipsis, style: st),
            ),
          ),
        ),
      ),
      if (_secs >= 3) Text('  $_time', style: st.copyWith(fontWeight: FontWeight.w500, color: soft)),
      if (done.isNotEmpty) ...[
        const SizedBox(width: 4),
        AnimatedRotation(turns: _open ? (rtl ? -0.25 : 0.25) : 0, duration: const Duration(milliseconds: 200), child: FwdIcon(size: 17, color: soft)),
      ],
    ]);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 260),
      opacity: _in ? 1 : 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open || done.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsetsDirectional.only(start: 10, bottom: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      for (final d in done)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(children: [
                            Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: tone.withValues(alpha: 0.55))),
                            const SizedBox(width: 13),
                            Flexible(child: Text(d, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.6, color: soft))),
                          ]),
                        ),
                    ]),
                  ),
          ),
          done.isEmpty ? line : InkWell(borderRadius: BorderRadius.circular(10), onTap: () => setState(() => _open = !_open), child: line),
        ]),
      ),
    );
  }
}

/// The same working line for what is made elsewhere in the talk (the video asked for in words).
class AskWorkingLine extends StatelessWidget {
  final String step;
  final int since;
  const AskWorkingLine({super.key, required this.step, required this.since});
  @override
  Widget build(BuildContext context) => _Working(step: step, since: since);
}

/// The three dots of the working line: they stand in a row, then go round one another and gather, and fall back into
/// their row, each growing and shrinking a little as it goes.
class _Dots extends CustomPainter {
  final Animation<double> a;
  final Color tone;
  _Dots(this.a, this.tone) : super(repaint: a);
  @override
  void paint(Canvas c, Size s) {
    final t = a.value * 2 * math.pi;
    final mid = Offset(s.width / 2, s.height / 2);
    // how far they are from a plain row: nothing at the head of the round, most in its middle
    final lift = math.pow(math.sin(t / 2), 2).toDouble();
    final p = Paint()..color = tone;
    for (var i = 0; i < 3; i++) {
      final row = Offset((i - 1) * 8.0, 0);
      final ang = t + i * 2 * math.pi / 3;
      final ring = Offset(math.cos(ang) * 7, math.sin(ang) * 5.5);
      final at = Offset.lerp(row, ring, lift)!;
      final r = 2.1 + 1.1 * (0.5 + 0.5 * math.sin(t * 2 + i * 2.1));
      c.drawCircle(mid + at, r, p);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.tone != tone;
}

/// The developer's word on the assistant, in his box: stopped or running, shown or hidden on «تصفح»,
/// and how many questions a reader has each day.
class AskDevCard extends StatelessWidget {
  const AskDevCard({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AskStore.I,
        builder: (context, _) {
          final a = AskStore.I;
          return GroupCard(title: tr('مساعد تبيان'), children: [
            SwitchListTile(
              secondary: const IconSquare(Sf.question_answer_rounded, kAskTone),
              title: Text(tr('المساعد يعمل'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(tr('إيقافه يُبقي دليل التطبيق وحده')),
              value: !a.off,
              onChanged: (v) => a.setConf(off: !v),
            ),
            SwitchListTile(
              secondary: const IconSquare(Sf.visibility_rounded, kAskTone),
              title: Text(tr('يظهر في التطبيق'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(tr('إخفاؤه يزيل بطاقته من «تصفح» وزرّه من البحث ومن لوح الآية، عند الجميع')),
              value: !a.hide,
              onChanged: (v) => a.setConf(hide: !v),
            ),
            SwitchListTile(
              secondary: const IconSquare(Sf.speed_rounded, kAskTone),
              title: Text(tr('مفتاح القارئ للجميع'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(tr('القارئ يضع مفتاحه من Google فتصير أسئلته على حصته. ما دام مطفأً فأنت وحدك تراه')),
              value: a.own,
              onChanged: (v) => a.setConf(own: v),
            ),
            GroupTile(
              icon: Sf.pin_rounded,
              color: kAskTone,
              title: tr('أسئلة كل قارئ في اليوم'),
              subtitle: ar(a.cap),
              onTap: () async {
                final v = await askText(context, 'أسئلة كل قارئ في اليوم', initial: '${a.cap}', type: TextInputType.number);
                final n = int.tryParse((v ?? '').trim());
                if (n != null && n >= 0 && n <= 500) a.setConf(cap: n);
              },
            ),
          ]);
        },
      );
}
