import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/lesson_cloud.dart';
import '../services/majlis_cloud.dart';
import '../services/notify.dart';
import '../services/pay.dart';
import '../services/supporters.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'majlis.dart' show askText, dateText;
import 'majlis_book.dart' show bookingState, trialText;
import 'majlis_family.dart';
import 'majlis_live.dart';
import 'majlis_sheikhs.dart' show SheikhMark;
import 'mushaf_lines.dart';
import 'page_route.dart';
import 'support_badge.dart';
import 'tasmee.dart';

const kMistakes = ['خطأ في الحفظ', 'خطأ في النطق', 'تشكيل', 'وقف خاطئ', 'انتقل إلى متشابه', 'تردّد', 'مدّ', 'غنّة', 'مخرج الحرف', 'ناقص تجويد', 'ضعيف جدًا', 'ضعيف', 'متوسط', 'متقن', 'ملاحظة'];
const _levels = ['لم يُقيَّم', 'يحتاج مراجعة', 'جيد', 'جيد جدًا', 'متقن'];
const _red = Color(0xFFC62828);

/// The subscription (or booking) card: one dark pane with the pale gold of the app's heads.
class SubCard extends StatelessWidget {
  final Sheikh s;
  final Booking b;
  final Widget? below;
  const SubCard({super.key, required this.s, required this.b, this.below});

  @override
  Widget build(BuildContext context) {
    final gold = paneTone(context);
    final dim = paneInk(context).withValues(alpha: 0.66);
    Widget cell(String t, String v) => Expanded(
          child: Column(children: [
            Text(tr(t), style: TextStyle(fontSize: 11.5, color: dim)),
            const SizedBox(height: 3),
            Text(v, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: paneInk(context))),
          ]),
        );
    final price = b.trial
        ? tr('مجانًا')
        : b.via == 'invite'
            ? tr('دعوة')
            : (b.amt > 0 ? '${money(b.amt)} ${tr('في الشهر')}' : '—');
    return DarkHead(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SheikhMark(s, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(b.trial ? 'بطاقة التجربة' : (b.on ? 'بطاقة الاشتراك' : 'بطاقة الحجز')), style: TextStyle(fontSize: 12.5, color: gold, fontWeight: FontWeight.w700)),
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: paneInk(context))),
            ]),
          ),
          if (supportLevel(b.amt) > 0) SupportSeal(level: supportLevel(b.amt), size: 26),
        ]),
        const SizedBox(height: 12),
        Text(b.name, style: TextStyle(fontSize: 14, color: paneInk(context).withValues(alpha: 0.9), fontWeight: FontWeight.w700)),
        Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: gold.withValues(alpha: 0.22)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          cell('النوع', b.solo ? '${tr('فردي')}\n${b.slot}' : tr('جماعي')),
          cell(b.on ? 'بدأ في' : 'حجز في', dateText(b.on ? b.startAt : b.at)),
          cell('الاشتراك', price),
        ]),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
            child: Text(b.trial && b.on && !b.trialOver ? '${tr(trialText(b.trialDays))} • ${tr('حتى')} ${dateText(b.trialEnd)}' : bookingState(b),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: gold)),
          ),
        ),
        if (below != null) below!,
      ]),
    );
  }
}

String trackText(Track t) => t.half > 0
    ? '${tr(t.half == 1 ? 'النصف الأول من صفحة' : 'النصف الثاني من صفحة')} ${ar(t.page)}'
    : t.page == t.lastPage
        ? '${tr('صفحة')} ${ar(t.page)}'
        : '${tr('من صفحة')} ${ar(t.page)} ${tr('إلى')} ${ar(t.lastPage)}';

String _amount(int a) => a == 1 ? tr('نصف صفحة') : (a == 2 ? tr('صفحة') : '${ar(a ~/ 2)} ${tr('صفحات')}');

Reciter _reciterOf(Track t) => kHifzReciters.firstWhere((r) => r.id == t.reciter, orElse: () => kHifzReciters.first);

/// The ayahs of a portion; half a page is cut between two ayahs.
(int, int)? trackAyahs(Track t) {
  final a = pageEnds(t.page), b = pageEnds(t.lastPage);
  if (a == null || b == null) return null;
  if (t.half == 0) return (a.$1, b.$2);
  final mid = (a.$1 + a.$2) ~/ 2;
  return t.half == 1 ? (a.$1, mid) : (mid < a.$2 ? mid + 1 : a.$2, a.$2);
}

/// The first meeting: what he came for, how much each time, from where, and which way.
Future<Track?> askTrack(BuildContext context, Track? now) {
  var t = now ?? const Track();
  final page = TextEditingController(text: '${t.pos ~/ 2 + 1}');
  return showModalBottomSheet<Track>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget pick<T>(String title, List<T> l, T cur, String Function(T) name, void Function(T) f) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, children: [for (final x in l) ChoiceChip(label: Text(name(x)), selected: x == cur, showCheckmark: false, onSelected: (_) => set(() => f(x)))]),
            ]),
          );
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), children: [
          SheetHeader(title: tr('اللقاء الأول: خطة الطالب'), onClose: () => Navigator.pop(c)),
          pick<int>('حاله', const [0, 1, 2, 3], t.kind, (i) => tr(Track.kinds[i]), (i) => t = t.copy(kind: i)),
          pick<int>('مقداره في كل درس', const [1, 2, 4, 10, 20, 40], t.amt, _amount, (a) => t = t.copy(amt: a)),
          pick<int>('اتجاهه', const [1, -1], t.dir, (d) => tr(d == 1 ? 'من الفاتحة إلى الناس' : 'من الناس إلى الفاتحة'), (d) {
            t = t.copy(dir: d);
            if (d == -1 && page.text == '1') page.text = '604';
          }),
          pick<Reciter>('يقلّد في الجديد القارئ', kHifzReciters, _reciterOf(t), (r) => r.name, (r) => t = t.copy(reciter: r.id)),
          TextField(controller: page, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('يبدأ من صفحة'))),
          const SizedBox(height: 16),
          SoftButton(
              label: tr('احفظ'),
              icon: Sf.check_rounded,
              onTap: () {
                final p = (int.tryParse(page.text.trim()) ?? 1).clamp(1, 604);
                // the page left as it was keeps its half
                final pos = now != null && now.dir == t.dir && now.pos ~/ 2 + 1 == p ? now.pos : (t.dir == 1 ? (p - 1) * 2 : p * 2 - 1);
                Navigator.pop(c, t.copy(pos: pos));
              }),
        ]),
      );
    }),
  );
}

/// The marks' list under a page: each word, what was wrong, and the sheikh's words.
class MarkList extends StatelessWidget {
  final List<LessonMark> marks;
  final void Function(LessonMark m)? onDelete;
  const MarkList(this.marks, {super.key, this.onDelete});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Column(children: [
      for (final m in marks)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Text(m.word.isEmpty ? '﴿${ar(QuranData.I.ayahs[m.g].a)}﴾' : m.word, style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 21, color: _red)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(m.type), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                if (m.note.isNotEmpty) Text(m.note, style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
              ]),
            ),
            if (onDelete != null) IconButton(icon: Icon(Sf.close_rounded, size: 18, color: soft), onPressed: () => onDelete!(m)),
          ]),
        ),
    ]);
  }
}

/// The sheikh listens to a student: a clean page of the mushaf; a touch on a word, or a long press on
/// an ayah, marks what was wrong in it. At the end all of it goes to the student alone.
class CorrectScreen extends StatefulWidget {
  final Sheikh s;
  final String uid, name;

  /// The lesson it happens in, when one is running: its people are told who recited.
  final String sid;
  const CorrectScreen({super.key, required this.s, required this.uid, required this.name, this.sid = ''});
  @override
  State<CorrectScreen> createState() => _CorrectScreenState();
}

class _CorrectScreenState extends State<CorrectScreen> {
  int page = 1;
  final Map<int, List<LessonMark>> pages = {};

  /// 0 between them alone, 1 the circle sees it but not him, 2 the circle and he see it.
  late int see = widget.sid.isEmpty ? 0 : 1;

  @override
  void initState() {
    super.initState();
    _cast();
    LessonCloud.I.track(widget.s, widget.uid).then((t) {
      if (!mounted || t == null) return;
      _t = t;
      if (here.isEmpty) _open(false);
    });
  }
  bool _busy = false;

  /// His place (null until the sheikh sets it), and whether the page open now is the new portion, read to
  /// him before he memorizes it.
  Track? _t;
  bool _new = false;

  void _open(bool fresh) {
    final t = fresh ? _t?.next : _t;
    if (t == null) return;
    setState(() => _new = fresh);
    _go(t.page);
  }

  List<LessonMark> get here => pages[page] ?? const [];

  @override
  void dispose() {
    if (see > 0) LessonCloud.I.unshow(widget.s);
    super.dispose();
  }

  void _cast() {
    if (see > 0) LessonCloud.I.show(widget.s, name: widget.name, uid: widget.uid, page: page, marks: here, hide: see == 1 && !_new);
  }

  void _go(int p) {
    setState(() => page = p.clamp(1, 604));
    _cast();
  }

  Future<void> _mark(int g, {String key = '', String word = ''}) async {
    HapticFeedback.selectionClick();
    final note = TextEditingController();
    var type = kMistakes[0];
    final ends = pageEnds(page);
    var to = g;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(c).bottom + 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SheetHeader(
                title: tr(word.isEmpty ? 'ملاحظة على الآية' : 'ملاحظة على الكلمة'),
                sub: '${surahName(QuranData.I.ayahs[g].s)} ${ar(QuranData.I.ayahs[g].a)}',
                onClose: () => Navigator.pop(c)),
            if (word.isNotEmpty) Text(word, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 28)),
            // an ayah alone, some ayahs after it, or the whole page
            if (word.isEmpty && ends != null)
              Row(children: [
                Expanded(child: Text(to == g ? tr('هذه الآية وحدها') : '${tr('إلى الآية')} ${ar(QuranData.I.ayahs[to].a)}', style: const TextStyle(fontWeight: FontWeight.w700))),
                IconButton(onPressed: to > g ? () => set(() => to--) : null, icon: const Icon(Sf.remove_circle_outline_rounded)),
                IconButton(onPressed: to < ends.$2 ? () => set(() => to++) : null, icon: const Icon(Sf.add_circle_outline_rounded)),
                TextButton(
                    onPressed: () => set(() {
                          g = ends.$1;
                          to = ends.$2;
                        }),
                    child: Text(tr('الصفحة كلها'))),
              ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final k in kMistakes) ChoiceChip(label: Text(tr(k)), selected: type == k, showCheckmark: false, onSelected: (_) => set(() => type = k)),
            ]),
            const SizedBox(height: 10),
            TextField(controller: note, minLines: 1, maxLines: 4, decoration: InputDecoration(hintText: tr('اكتب ملاحظة إن شئت'))),
            const SizedBox(height: 14),
            SoftButton(label: tr('ضع العلامة'), icon: Sf.check_rounded, onTap: () => Navigator.pop(c, true)),
          ]),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => (pages[page] ??= []).add(LessonMark(g: g, to: word.isEmpty ? to : g, key: key, word: word, type: type, note: note.text.trim())));
    _cast();
  }

  Set<String> get _keys => markKeys(page, here);

  Future<void> _finish() async {
    var level = 0, rep = 0, go = true;
    final note = TextEditingController(), next = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), children: [
            SheetHeader(title: tr('انتهى التسميع'), sub: widget.name, onClose: () => Navigator.pop(c)),
            Text(tr('التقدير'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (var i = 1; i < _levels.length; i++) ChoiceChip(label: Text(tr(_levels[i])), selected: level == i, showCheckmark: false, onSelected: (_) => set(() => level = i)),
            ]),
            const SizedBox(height: 12),
            Text(tr('يكرّرها قبل الدرس القادم'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final n in const [0, 3, 5, 10])
                ChoiceChip(label: Text(n == 0 ? tr('بلا تكرار') : '$n ${tr('مرات')}'), selected: rep == n, showCheckmark: false, onSelected: (_) => set(() => rep = n)),
            ]),
            if (_t?.next != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: go,
                onChanged: (v) => set(() => go = v),
                title: Text(tr('أتقنها، ينتقل إلى الجديد'), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(go ? '${tr('الدرس القادم')}: ${trackText(_t!.next!)}' : '${tr('يعيد')}: ${trackText(_t!)}', style: const TextStyle(fontSize: 12.5)),
              ),
            TextField(controller: note, minLines: 1, maxLines: 4, decoration: InputDecoration(labelText: tr('ملاحظة عامة للطالب'))),
            TextField(controller: next, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: tr('واجب الدرس القادم'))),
            const SizedBox(height: 16),
            SoftButton(label: tr('أرسلها للطالب وحده'), icon: Sf.check_rounded, onTap: () => Navigator.pop(c, true)),
          ]),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    pages.putIfAbsent(page, () => []);
    final sent = await LessonCloud.I.add(widget.s, widget.uid, {
      'kind': 'here',
      'pages': pagesMap(pages),
      'level': level,
      'rep': rep,
      'note': note.text.trim(),
      'next': next.text.trim(),
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!sent) {
      toast(context, tr('تعذّر الإرسال، تأكد من الإنترنت'));
      return;
    }
    final to = _t?.next;
    if (go && to != null) await LessonCloud.I.setTrack(widget.s, widget.uid, to);
    if (!mounted) return;
    LessonCloud.I.unask(widget.s, widget.uid);
    if (widget.sid.isNotEmpty) {
      // everyone learns that he recited; how he was judged is for the sheikh's own record
      RoomCloud.say(widget.s, widget.sid, 'done', name: widget.name);
      if (level > 0) RoomCloud.say(widget.s, widget.sid, 'done', name: widget.name, text: _levels[level], toSheikh: true);
    }
    toast(context, tr('وصلت الملاحظات إلى الطالب'));
    pages.clear();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return PopScope(
      canPop: pages.values.every((l) => l.isEmpty),
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final out = await showDialog<bool>(
          context: context,
          builder: (c) => GlassDialog(title: Text(tr('تخرج دون إرسال الملاحظات؟')), actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('ابقَ'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('اخرج'))),
          ]),
        );
        if (out != true || !mounted) return;
        setState(pages.clear);
        WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? Navigator.of(this.context).pop() : null);
      },
      child: Scaffold(
        appBar: GlassAppBar(title: Text('${tr('تسميع')} ${widget.name}')),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: LensTabs(
                  items: [(null, tr('بيننا فقط')), (null, tr('للجميع إلا هو')), (null, tr('للجميع'))],
                  selected: see,
                  onChanged: (i) {
                    setState(() => see = i);
                    i == 0 ? LessonCloud.I.unshow(widget.s) : _cast();
                  }),
            ),
            if (_t != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  Expanded(child: SoftButton(label: '${tr('يُسمِّع')}: ${trackText(_t!)}', icon: Sf.mic_rounded, soft: _new, height: 44, onTap: () => _open(false))),
                  if (_t!.next != null) ...[
                    const SizedBox(width: 8),
                    Expanded(child: SoftButton(label: '${tr('تلقين')}: ${trackText(_t!.next!)}', icon: Sf.menu_book_rounded, soft: !_new, height: 44, onTap: () => _open(true))),
                  ],
                ]),
              ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(tooltip: tr('السابقة'), onPressed: page > 1 ? () => _go(page - 1) : null, icon: const Icon(Sf.chevron_right_rounded)),
              TextButton(
                onPressed: () async {
                  final v = await askText(context, 'رقم الصفحة', type: TextInputType.number, ok: 'اذهب');
                  final n = int.tryParse((v ?? '').trim());
                  if (n != null && mounted) _go(n);
                },
                child: Text('${tr('صفحة')} ${ar(page)}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              IconButton(tooltip: tr('التالية'), onPressed: page < 604 ? () => _go(page + 1) : null, icon: const Icon(Sf.chevron_left_rounded)),
            ]),
            Expanded(
              child: MushafLinesPage(
                key: ValueKey('c$page'),
                page: page,
                showInfo: false,
                marks: _keys,
                onLongPress: (g) => _mark(g),
                onWordTap: (k, w) => w.end ? _mark(w.g) : _mark(w.g, key: k, word: w.t),
              ),
            ),
            if (here.isEmpty)
              Padding(padding: const EdgeInsets.all(8), child: Text(tr('اضغط كلمة، أو اضغط مطوّلًا على آية، لتضع عليها ملاحظة'), style: TextStyle(fontSize: 12.5, color: soft)))
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 130),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: MarkList(here, onDelete: (m) {
                    setState(() => pages[page]!.remove(m));
                    _cast();
                  }),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SoftButton(label: tr('انتهى التسميع'), icon: Sf.check_rounded, onTap: _busy ? null : _finish),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The first and the last ayah on a page.
(int, int)? pageEnds(int page) {
  if (!MushafLayout.I.ready) return null;
  final gs = [for (final l in MushafLayout.I.pages[page - 1]) for (final w in l.words) w.g];
  return gs.isEmpty ? null : (gs.first, gs.last);
}

/// How his lessons were judged, as one circle cut into coloured parts, each as wide as its share; a touch on
/// a part (or its name) puts it in the middle.
class FileRings extends StatefulWidget {
  final List<Lesson> all;
  const FileRings(this.all, {super.key});
  @override
  State<FileRings> createState() => _FileRingsState();
}

class _FileRingsState extends State<FileRings> {
  int _on = -1;
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), dark = isDark(context);
    int lv(int n) => widget.all.where((l) => l.kind == 'here' && l.level == n).length;
    final parts = <(String, int, Color)>[
      ('متقن', lv(4), const Color(0xFF2E7D5B)),
      ('جيد جدًا', lv(3), const Color(0xFF7FA650)),
      ('جيد', lv(2), const Color(0xFFD9A441)),
      ('يحتاج مراجعة', lv(1), const Color(0xFFC4572F)),
      ('غاب', widget.all.where((l) => l.kind == 'away').length, dark ? const Color(0xFF5B5750) : const Color(0xFFB9B2A6)),
    ];
    final sum = parts.fold(0, (a, p) => a + p.$2);
    final cur = _on >= 0 && parts[_on].$2 > 0 ? parts[_on] : null;
    return Row(children: [
      SizedBox(
        width: 148,
        height: 148,
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _Slices([for (final p in parts) (p.$2, p.$3)], cur == null ? -1 : _on, soft.withValues(alpha: 0.15))),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(cur == null ? ar(sum) : '${(cur.$2 * 100 / sum).round()}%', style: TextStyle(fontSize: 27, height: 1.2, fontWeight: FontWeight.w800, color: cur?.$3)),
              Text(tr(cur == null ? 'درس' : cur.$1), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
            ]),
          ),
        ]),
      ),
      const SizedBox(width: 20),
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < parts.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _on = _on == i ? -1 : i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Container(width: 11, height: 11, decoration: BoxDecoration(color: parts[i].$3, shape: BoxShape.circle)),
                  const SizedBox(width: 9),
                  Expanded(child: Text(tr(parts[i].$1), style: TextStyle(fontSize: 13.5, fontWeight: _on == i ? FontWeight.w800 : FontWeight.w600))),
                  Text(ar(parts[i].$2), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: soft)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class _Slices extends CustomPainter {
  final List<(int, Color)> parts;
  final int on;
  final Color empty;
  const _Slices(this.parts, this.on, this.empty);
  @override
  void paint(Canvas canvas, Size size) {
    const wide = 24.0, full = 6.283185307179586;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - wide / 2 - 3);
    final p = Paint()..style = PaintingStyle.stroke;
    final sum = parts.fold(0, (a, x) => a + x.$1);
    if (sum == 0) {
      canvas.drawArc(rect, 0, full, false, p..strokeWidth = wide..color = empty);
      return;
    }
    final gap = parts.where((x) => x.$1 > 0).length > 1 ? 0.045 : 0.0;
    var a = -full / 4;
    for (var i = 0; i < parts.length; i++) {
      final w = full * parts[i].$1 / sum;
      if (w == 0) continue;
      canvas.drawArc(rect, a + gap / 2, w - gap, false, p..strokeWidth = i == on ? wide + 6 : wide..color = on < 0 || on == i ? parts[i].$2 : parts[i].$2.withValues(alpha: 0.35));
      a += w;
    }
  }

  @override
  bool shouldRepaint(_Slices o) => true;
}

/// The words drawn red on a page: those marked, and the whole ayah when the mark is on the ayah.
Set<String> markKeys(int page, List<LessonMark> marks) {
  final gs = {
    for (final m in marks)
      if (m.key.isEmpty && m.bad)
        for (var g = m.g; g <= m.to; g++) g
  };
  final out = {for (final m in marks) if (m.key.isNotEmpty && m.bad) m.key};
  if (gs.isEmpty || !MushafLayout.I.ready) return out;
  final lines = MushafLayout.I.pages[page - 1];
  for (var i = 0; i < lines.length; i++) {
    for (var k = 0; k < lines[i].words.length; k++) {
      if (gs.contains(lines[i].words[k].g)) out.add('$i:$k');
    }
  }
  return out;
}

/// A lesson as the student reads it: the page with its marks, and reciting it again as many times as asked.
class LessonScreen extends StatefulWidget {
  final Lesson l;
  final bool student;
  const LessonScreen(this.l, {super.key, this.student = true});
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int _at = 0, _did = 0;
  late final _pages = widget.l.pages.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  String get _k => 'lessonRep:${widget.l.id}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => mounted ? setState(() => _did = p.getInt(_k) ?? 0) : null);
  }

  Future<void> _again(int page) async {
    TasmeeScreen.lastDone = false;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: page, autoStart: true, onePage: true)));
    if (!TasmeeScreen.lastDone || !mounted) return;
    setState(() => _did++);
    (await SharedPreferences.getInstance()).setInt(_k, _did);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final brown = brownOf(context), soft = softInk(context);
    final cur = _pages.isEmpty ? null : _pages[_at.clamp(0, _pages.length - 1)];
    return Scaffold(
      appBar: GlassAppBar(title: Text('${tr('درس')} ${dateText(l.at)}')),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 40)), children: [
        SoftCard(
          tint: brown,
          radius: 22,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${tr(_levels[l.level.clamp(0, 4)])} • ${tr('الملاحظات')}: ${ar(l.mistakes)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (l.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(l.note, style: const TextStyle(fontSize: 14, height: 1.7))),
            if (l.next.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${tr('واجب الدرس القادم')}: ${l.next}', style: TextStyle(fontSize: 13.5, height: 1.7, fontWeight: FontWeight.w700, color: brown))),
          ]),
        ),
        if (_pages.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, children: [
              for (var i = 0; i < _pages.length; i++)
                ChoiceChip(label: Text('${tr('صفحة')} ${ar(_pages[i].key)}'), selected: i == _at, showCheckmark: false, onSelected: (_) => setState(() => _at = i)),
            ]),
          ),
        if (cur != null) ...[
          const SizedBox(height: 10),
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.all(6),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.62,
              child: MushafLinesPage(key: ValueKey('l${cur.key}'), page: cur.key, showInfo: false, marks: markKeys(cur.key, cur.value), onLongPress: (_) {}),
            ),
          ),
          if (cur.value.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: SoftCard(radius: 20, child: MarkList(cur.value))),
          if (widget.student) ...[
            const SizedBox(height: 14),
            if (l.rep > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(children: [
                  Text('${tr('سمّعتَها')} ${ar(_did)} ${tr('من')} ${ar(l.rep)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _did >= l.rep ? brown : soft)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: (_did / l.rep).clamp(0, 1).toDouble(), minHeight: 6, borderRadius: BorderRadius.circular(3), color: brown, backgroundColor: brown.withValues(alpha: 0.15)),
                ]),
              ),
            SoftButton(label: tr('سمّع هذه الصفحة'), icon: Sf.mic_rounded, onTap: () => _again(cur.key)),
          ],
        ],
      ]),
    );
  }
}

/// A student with his sheikh: the lessons, his presence and his plan. The sheikh writes here; the student reads.
class StudentFileScreen extends StatelessWidget {
  final Sheikh s;
  final Booking b;
  final bool sheikh;
  const StudentFileScreen({super.key, required this.s, required this.b, required this.sheikh});

  Future<void> _away(BuildContext context, String kind) async {
    var days = 1;
    if (kind == 'sheikh') {
      final n = await showDialog<int>(
        context: context,
        builder: (c) => GlassDialog(
          title: Text(tr('كم يومًا تُضاف إلى اشتراكه؟')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final n in const [1, 2, 3, 7])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: TextButton(onPressed: () => Navigator.pop(c, n), child: Text(tr(n == 7 ? '7 أيام' : trialText(n)))),
              ),
          ]),
        ),
      );
      if (n == null || !context.mounted) return;
      days = n;
      if (b.via == 'stripe') {
        final e = await Pay.I.extra(sheikhId: s.id, uid: b.uid, days: days);
        if (e != null) {
          if (context.mounted) toast(context, tr(e));
          return;
        }
      } else if (!await LessonCloud.I.giveDays(s, b.uid, days)) {
        if (context.mounted) toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
        return;
      }
    }
    final ok = await LessonCloud.I.add(s, b.uid, {'kind': kind, if (kind == 'sheikh') 'days': days});
    if (context.mounted) toast(context, tr(ok ? 'حُفظ في السجل' : 'تعذّر الحفظ، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context), soft = softInk(context);
    final plan = '${b.d['plan'] ?? ''}'.trim().isNotEmpty ? '${b.d['plan']}' : '${s.d['plan'] ?? ''}';
    return Scaffold(
      appBar: GlassAppBar(title: Text(sheikh ? b.name : tr('دروسي عند الشيخ'))),
      body: StreamBuilder<List<Lesson>>(
        stream: LessonCloud.I.lessons(s, b.uid, sheikh: sheikh),
        builder: (context, snap) {
          final raw = snap.data ?? const <Lesson>[];
          final all = [for (final l in raw) if (l.kind != 'private') l];
          final mine = raw.where((l) => l.kind == 'private').firstOrNull?.note ?? '';
          final came = all.where((l) => l.kind == 'here').length, away = all.where((l) => l.kind == 'away').length;
          return ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 40)), children: [
            SubCard(s: s, b: b),
            const SizedBox(height: 20),
            FileRings(all),
            const SizedBox(height: 20),
            if (sheikh) ...[
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final v = await askText(context, 'ملاحظاتي عن الطالب (لا يراها)', initial: mine, lines: 5);
                  if (v == null) return;
                  final ok = await LessonCloud.I.setPrivate(s, b.uid, v.trim());
                  if (context.mounted) toast(context, tr(ok ? 'حُفظت' : 'تعذّر الحفظ، تأكد من الإنترنت'));
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 14),
                  child: Text(mine.isEmpty ? tr('اكتب ملاحظاتك عنه، تراها أنت كلما فتحت ملفه') : mine, style: TextStyle(fontSize: 14, height: 1.7, color: mine.isEmpty ? soft : null)),
                ),
              ),
              SoftButton(
                  label: tr('ابدأ التسميع'),
                  icon: Sf.mic_rounded,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CorrectScreen(s: s, uid: b.uid, name: b.name)))),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: SoftButton(label: tr('غاب الطالب'), icon: Sf.close_rounded, soft: true, height: 46, onTap: () => _away(context, 'away'))),
                const SizedBox(width: 8),
                Expanded(child: SoftButton(label: tr('غبتُ عنه: عوّضه'), icon: Sf.add_rounded, soft: true, height: 46, onTap: () => _away(context, 'sheikh'))),
              ]),
              const SizedBox(height: 12),
            ],
            TrackCard(s: s, b: b, sheikh: sheikh),
            const SizedBox(height: 12),
            FamilyDoors(s: s, b: b, sheikh: sheikh),
            const SizedBox(height: 12),
            SoftCard(
              radius: 22,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(tr('خطة الأسبوع'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  if (sheikh)
                    IconButton(
                      icon: Icon(Sf.edit_rounded, size: 19, color: brown),
                      onPressed: () async {
                        final v = await askText(context, 'خطة الأسبوع لهذا الطالب', initial: plan, lines: 6);
                        if (v == null) return;
                        final ok = await LessonCloud.I.setPlan(s, b.uid, v.trim());
                        if (context.mounted) toast(context, tr(ok ? 'حُفظت الخطة' : 'تعذّر الحفظ، تأكد من الإنترنت'));
                      },
                    ),
                ]),
                Text(plan.trim().isEmpty ? tr('لم تُكتب خطة بعد') : plan, style: TextStyle(fontSize: 14, height: 1.8, color: plan.trim().isEmpty ? soft : null)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
              child: Text('${tr('السجل')} • ${tr('حضر')} ${ar(came)} • ${tr('غاب')} ${ar(away)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            if (snap.hasError) Text(tr('تعذّر فتح السجل، تأكد من الإنترنت.'), textAlign: TextAlign.center, style: TextStyle(color: soft)),
            if (all.isEmpty && !snap.hasError) Padding(padding: const EdgeInsets.all(14), child: Text(tr('لا دروس بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft))),
            for (final l in all)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SoftCard(
                  radius: 20,
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(l.kind == 'here' ? Sf.menu_book_rounded : Sf.schedule_rounded, color: brown),
                    title: Text(
                        l.kind == 'here'
                            ? '${tr('تسميع')} • ${tr(_levels[l.level.clamp(0, 4)])}'
                            : tr(l.kind == 'away' ? 'غاب الطالب' : 'غاب الشيخ'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    subtitle: Text(
                        '${dateText(l.at)}${l.kind == 'here' ? ' • ${tr('الملاحظات')}: ${ar(l.mistakes)}' : ''}${l.days > 0 ? ' • ${tr('أيام أُضيفت')}: ${ar(l.days)}' : ''}',
                        style: TextStyle(fontSize: 12.5, color: soft)),
                    onTap: l.kind == 'here' ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LessonScreen(l, student: !sheikh))) : null,
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// Today's portion and the new one after it, on the student's file.
class TrackCard extends StatefulWidget {
  final Sheikh s;
  final Booking b;
  final bool sheikh;
  const TrackCard({super.key, required this.s, required this.b, required this.sheikh});
  @override
  State<TrackCard> createState() => _TrackCardState();
}

class _TrackCardState extends State<TrackCard> {
  late Track? _t = Track.of(widget.b.d['track']);

  @override
  void initState() {
    super.initState();
    if (!widget.s.demo) LessonCloud.I.track(widget.s, widget.b.uid).then((t) => mounted && t != null ? setState(() => _t = t) : null);
  }

  Future<void> _edit() async {
    final t = await askTrack(context, _t);
    if (t == null || !mounted) return;
    final ok = await LessonCloud.I.setTrack(widget.s, widget.b.uid, t);
    if (!mounted) return;
    if (ok) setState(() => _t = t);
    toast(context, tr(ok ? 'حُفظت الخطة' : 'تعذّر الحفظ، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) {
    final t = _t, soft = softInk(context), brown = brownOf(context);
    if (t == null) {
      return widget.sheikh
          ? SoftButton(label: tr('اللقاء الأول: حدّد خطته'), icon: Sf.edit_rounded, onTap: _edit)
          : Text(tr('يحدّد الشيخ خطتك في اللقاء الأول'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: soft));
    }
    Widget line(String a, Track x, bool test) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: x.page, follow: !test))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Icon(test ? Sf.mic_rounded : Sf.menu_book_rounded, size: 20, color: brown),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(a), style: TextStyle(fontSize: 12.5, color: soft)),
                  Text(trackText(x), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                ]),
              ),
              const FwdIcon(),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      IjazaRoad(t),
      const SizedBox(height: 12),
      SoftCard(
      radius: 22,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('${tr(Track.kinds[t.kind])} • ${_amount(t.amt)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          if (widget.sheikh) IconButton(icon: Icon(Sf.edit_rounded, size: 19, color: brown), onPressed: _edit),
        ]),
        line('يُسمِّعه في الدرس القادم', t, true),
        if (t.next != null) ...[
          line('الجديد بعده، يقرؤه مع الشيخ أولًا', t.next!, false),
          const SizedBox(height: 6),
          SoftButton(
              label: '${tr('اسمع الجديد وردّد')} • ${_reciterOf(t).name}',
              icon: Sf.headphones_rounded,
              soft: true,
              height: 46,
              onTap: () {
                final r = trackAyahs(t.next!);
                if (r != null) AudioCtl.I.playRange(r.$1, r.$2, reciter: _reciterOf(t));
              }),
        ],
      ]),
      ),
    ]);
  }
}

/// Under the student's card on the sheikh's page: asks to recite, opens his lessons, follows the circle.
class StudentDoors extends StatefulWidget {
  final Sheikh s;
  final Booking b;
  const StudentDoors({super.key, required this.s, required this.b});
  @override
  State<StudentDoors> createState() => _StudentDoorsState();
}

class _StudentDoorsState extends State<StudentDoors> {
  late final Stream<bool> _ask = LessonCloud.I.asking(widget.s);
  late final Stream<Map<String, dynamic>?> _live = LessonCloud.I.live(widget.s);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant StudentDoors old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final b = widget.b;
    Pay.I.addDays((b.d['extra'] as num? ?? 0).toInt());
    remindSlots([if (b.solo) (b.slot, widget.s.name)]);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, b = widget.b;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 10),
      if (b.on) RoomDoor(s: s, name: b.name, sheikh: false),
      const SizedBox(height: 8),
      if (b.on)
        StreamBuilder<bool>(
          stream: _ask,
          builder: (context, v) {
            final on = v.data == true;
            final button = SoftButton(
              label: tr(on ? 'الشيخ يرى أنك تنتظر • اضغط للإلغاء' : 'أريد أن أُسمِّع الآن'),
              icon: Sf.mic_rounded,
              soft: on,
              height: 48,
              onTap: () async {
                final ok = on ? await LessonCloud.I.unask(s, Cloud.I.uid) : await LessonCloud.I.ask(s, b.name);
                if (context.mounted && !ok) toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
              },
            );
            return on ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [button, MyTurn(s)]) : button;
          },
        ),
      const SizedBox(height: 8),
      SoftButton(
          label: tr('دروسي وملاحظات الشيخ'),
          icon: Sf.menu_book_rounded,
          soft: true,
          height: 48,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentFileScreen(s: s, b: b, sheikh: false)))),
      if (b.on)
        StreamBuilder<Map<String, dynamic>?>(
          stream: _live,
          builder: (context, v) => v.data == null || v.hasError
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SoftButton(
                      label: '${tr('تابع التسميع الجاري')} • ${v.data!['name']}',
                      icon: Sf.groups_rounded,
                      height: 48,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FollowScreen(s)))),
                ),
        ),
    ]);
  }
}

/// The circle follows the page the sheikh is marking now.
class FollowScreen extends StatefulWidget {
  final Sheikh s;
  const FollowScreen(this.s, {super.key});
  @override
  State<FollowScreen> createState() => _FollowScreenState();
}

class _FollowScreenState extends State<FollowScreen> {
  late final _live = LessonCloud.I.live(widget.s);
  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>?>(
        stream: _live,
        builder: (context, v) {
          final m = v.hasError ? null : v.data;
          final page = ((m?['page'] as num?)?.toInt() ?? 1).clamp(1, 604);
          final marks = [for (final x in (m?['marks'] as List? ?? const [])) LessonMark.of(x as Map)];
          return Scaffold(
            appBar: GlassAppBar(title: Text(m == null ? tr('التسميع') : '${m['name']}')),
            body: m == null
                ? Center(child: Text(tr('انتهى التسميع')))
                : SafeArea(
                    child: Column(children: [
                      Expanded(child: MushafLinesPage(key: ValueKey('f$page'), page: page, showInfo: false, marks: markKeys(page, marks), onLongPress: (_) {})),
                      if (marks.isNotEmpty)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 170),
                          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 10), child: MarkList(marks.reversed.toList())),
                        ),
                    ]),
                  ),
          );
        },
      );
}

/// «دورك الثاني»: under the button of one who waits to recite.
class MyTurn extends StatefulWidget {
  final Sheikh s;
  const MyTurn(this.s, {super.key});
  @override
  State<MyTurn> createState() => _MyTurnState();
}

class _MyTurnState extends State<MyTurn> {
  late final _turn = LessonCloud.I.turn(widget.s);
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: _turn,
        builder: (context, v) => (v.data ?? 0) == 0 ? const SizedBox.shrink() : TurnText(v.data!),
      );
}

class TurnText extends StatelessWidget {
  final int n;
  const TurnText(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(n == 1 ? tr('أنت التالي في التسميع') : '${tr('قبلك في الدور')}: ${ar(n - 1)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: brownOf(context))),
      );
}

/// Who waits to recite, at the head of the sheikh's bookings.
class QueueCard extends StatefulWidget {
  final Sheikh s;
  final String sid;
  const QueueCard(this.s, {super.key, this.sid = ''});
  @override
  State<QueueCard> createState() => _QueueCardState();
}

class _QueueCardState extends State<QueueCard> {
  String _told = '';
  late final _q = LessonCloud.I.queue(widget.s).map((l) {
    // each who waits is told his turn, only when the order changed
    final order = [for (final x in l) x.$1], now = order.join(' ');
    if (now != _told) {
      _told = now;
      LessonCloud.I.tellTurns(widget.s, order);
    }
    return l;
  });
  @override
  Widget build(BuildContext context) => widget.s.demo
      ? const SizedBox.shrink()
      : StreamBuilder<List<(String, String)>>(
          stream: _q,
          builder: (context, v) {
            final l = v.data ?? const <(String, String)>[];
            if (l.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SoftCard(
                radius: 22,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('ينتظرون التسميع'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  for (final (uid, name) in l)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Sf.person_rounded, color: brownOf(context)),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: const FwdIcon(),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CorrectScreen(s: widget.s, uid: uid, name: name, sid: widget.sid))),
                    ),
                ]),
              ),
            );
          },
        );
}

/// A weekly time written in words («السبت 8:00 مساءً») as (weekday, minute), or null when it names no clock.
(int, int)? slotTime(String t) {
  const days = {'سبت': 6, 'أحد': 7, 'احد': 7, 'اثنين': 1, 'إثنين': 1, 'ثلاثاء': 2, 'أربعاء': 3, 'اربعاء': 3, 'خميس': 4, 'جمعة': 5};
  var x = t;
  for (var i = 0; i < 10; i++) {
    x = x.replaceAll(String.fromCharCode(0x660 + i), '$i');
  }
  final d = days.entries.where((e) => x.contains(e.key)).firstOrNull?.value;
  final m = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(x);
  if (d == null || m == null) return null;
  var h = int.parse(m[1]!);
  final min = int.parse(m[2] ?? '0');
  if (h > 23 || min > 59) return null;
  final after = m.end <= x.length ? x.substring(m.end).trim() : '';
  if ((after.startsWith('م') || after.toLowerCase().startsWith('pm')) && h < 12) h += 12;
  if ((after.startsWith('ص') || after.toLowerCase().startsWith('am')) && h == 12) h = 0;
  return (d, h * 60 + min);
}

String _set = '';

/// A reminder a quarter of an hour before each weekly time alone: (its words, with whom).
void remindSlots(List<(String, String)> l) {
  final k = '$l';
  if (k == _set) return;
  _set = k;
  final out = <(int, int, String)>[];
  for (final (slot, who) in l) {
    final t = slotTime(slot);
    if (t == null) continue;
    var (d, m) = t;
    m -= 15;
    if (m < 0) {
      m += 1440;
      d = d == 1 ? 7 : d - 1;
    }
    out.add((d, m, '$who • $slot'));
  }
  Notify.syncSlots(out);
}
