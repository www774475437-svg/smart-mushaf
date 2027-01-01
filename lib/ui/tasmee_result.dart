import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';
import '../data/layout.dart';
import '../data/quran.dart';
import '../services/audio.dart';
import '../services/store.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'sf.dart';
import 'hints.dart';
import 'voice_kit.dart' show hearAyah;

/// What one recitation came to, for the page of its result.
class TasResult {
  /// «صفحة 526», or the name of what he was asked for.
  final String title;
  final int pages, mins;

  /// He reached the last word of what was asked; otherwise he stopped in the middle.
  final bool done;

  /// Every word in its order: its ayah, its text, and what became of it (1 right, 2 left or changed, 3 told,
  /// 4 its vowels, 6 skipped, 0 not reached).
  final List<(int, String, int)> said;

  /// A place he went from to one like it: where he was, and where he went.
  final Map<int, int> slips;

  /// Where each ayah begins in the recording, in thousandths of a second.
  final Map<int, int> at;

  /// The recording of the whole recitation and its length; null when none was kept.
  final Future<(String, int)?> tape;

  /// The next page waits for him: the main button goes on to it.
  final bool next;
  const TasResult({required this.title, required this.pages, required this.mins, required this.done, required this.said, required this.slips, required this.at, required this.tape, this.next = false});
}

/// The result of a recitation, as a page of its own (asked 2027-01-01: not a sheet over the mushaf): his whole
/// recitation to hear at the head, the count, and every ayah he slipped in with its place in the recording.
///
/// It closes with 'again' (the same page once more), 'next', 'fix' (the ayahs he slipped in) or 'review'.
class TasResultPage extends StatefulWidget {
  final TasResult r;
  const TasResultPage(this.r, {super.key});
  @override
  State<TasResultPage> createState() => _TasResultPageState();
}

class _TasResultPageState extends State<TasResultPage> {
  static const Color _cRed = Color(0xFFD23B30), _cSkip = Color(0xFF6A4BC4), _cHint = Color(0xFFE08600), _cTk = Color(0xFF2F6FDB), _cAlike = Color(0xFF128C7E);
  int _kind = 0; // 0 all, else the kind of slip shown
  String? _path;
  int _len = 0;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
    // a tip for what is new on this page, once (asked 2027-01-01)
    if (widget.r.said.any((w) => w.$3 == 2 || w.$3 == 3 || w.$3 == 4 || w.$3 == 6)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Hints.show(context, 'tas_result', tr('اضغط «صوتك» عند أي آية أخطأت فيها لتسمع تلاوتك هناك، و«القارئ» لتسمعها صحيحة.'), icon: Sf.volume_up_rounded, over: 150);
      });
    }
    widget.r.tape.then((t) {
      if (!mounted) return;
      setState(() {
        _asked = true;
        _path = t?.$1;
        _len = t?.$2 ?? 0;
      });
    });
  }

  @override
  void dispose() {
    Hints.drop('tas_result');
    // the page goes, and his voice with it
    final a = AudioCtl.I;
    if (_path != null && a.mine.value == _path && !a.active) a.stop();
    super.dispose();
  }

  Color _of(int st) => st == 2 ? _cRed : (st == 6 ? _cSkip : (st == 3 ? _cHint : (st == 4 ? _cTk : Colors.transparent)));

  /// His own voice from [ms] on; with none, from where the player stands.
  void _hear([int? ms]) {
    final p = _path;
    if (p == null) return;
    HapticFeedback.selectionClick();
    final a = AudioCtl.I;
    final me = a.mine.value == p && !a.active;
    if (!me) {
      unawaited(a.playMine(p, from: ms == null ? null : Duration(milliseconds: ms)));
      return;
    }
    if (ms != null) a.player.seek(Duration(milliseconds: ms));
    if (!a.player.playing) unawaited(a.player.play());
  }

  String _time(int ms) => '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final q = QuranData.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1B1B1D);
    final soft = softInk(context), brown = brownOf(context);
    var ok = 0, red = 0, hint = 0, tk = 0, skip = 0, run = 0, best = 0;
    final by = <int, List<(String, int)>>{};
    for (final (g, t, st) in r.said) {
      (by[g] ??= []).add((t, st));
      if (st == 1) {
        ok++;
        best = math.max(best, ++run);
      } else if (st != 0) {
        run = 0;
      }
      if (st == 2) red++;
      if (st == 3) hint++;
      if (st == 4) tk++;
      if (st == 6) skip++;
    }
    final all = ok + red + hint + tk + skip;
    final pct = all == 0 ? 0 : (100 * ok / all).round();
    final verdict = pct >= 98
        ? 'حفظ متقن'
        : pct >= 90
        ? 'حفظ جيد يحتاج تثبيتًا'
        : pct >= 75
        ? 'يحتاج مراجعة'
        : 'يحتاج إعادة حفظ';
    final vColor = pct >= 98 ? const Color(0xFF2E9E5B) : (pct >= 90 ? kGoldDeep : (pct >= 75 ? Colors.orange.shade800 : Colors.red.shade700));
    bool has(int g, int k) => k == 9 ? r.slips.containsKey(g) : by[g]!.any((w) => w.$2 == k);
    final wrong = [for (final g in by.keys) if (by[g]!.any((w) => w.$2 == 2 || w.$2 == 3 || w.$2 == 4 || w.$2 == 6)) g];
    final shown = [for (final g in wrong) if (_kind == 0 || has(g, _kind)) g];
    final again = {for (final m in UserStore.I.mistakes) m.g: m.count};
    final kinds = <(int, String, int, Color)>[
      (0, 'الكل', wrong.length, brown),
      if (red > 0) (2, 'ترك أو تبديل', red, _cRed),
      if (skip > 0) (6, 'تخطٍّ', skip, _cSkip),
      if (hint > 0) (3, 'تذكير', hint, _cHint),
      if (tk > 0) (4, 'تشكيل', tk, _cTk),
    ];
    final secs = _len ~/ 1000;

    Widget head(String t, {String? sub}) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(22, 22, 22, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(tr(t), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(width: 8),
            if (sub != null) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(sub, style: TextStyle(fontSize: 12.5, color: soft))),
          ]),
        );

    Widget fact(IconData icon, String n, String label) => Expanded(
          child: Column(children: [
            Icon(icon, size: 19, color: soft),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), style: TextStyle(fontSize: 11.5, color: soft))),
          ]),
        );

    Widget bar(String name, int v, Color c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 74, child: Text(tr(name), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.8)))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: v.clamp(0, 100) / 100, minHeight: 7, color: c, backgroundColor: c.withValues(alpha: 0.14)),
              ),
            ),
            SizedBox(width: 50, child: Text('${ar(v.clamp(0, 100))}٪', textAlign: TextAlign.end, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c))),
          ]),
        );

    return Scaffold(
      appBar: GlassAppBar(
        automaticallyImplyLeading: false,
        title: Column(children: [
          Text(tr('نتيجة التسميع'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text('${r.title}${r.pages > 1 ? ' • ${ar(r.pages)} ${tr('صفحات')}' : ''}', style: const TextStyle(fontSize: 12, color: kGoldDeep, fontWeight: FontWeight.w700)),
        ]),
        centerTitle: true,
        actions: [BarIcon(tooltip: tr('إغلاق'), icon: const Icon(Sf.close_rounded), onPressed: () => Navigator.pop(context))],
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 10, bottom: 24),
        children: [
          // ---- his own recitation, whole
          if (_path != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: SoftCard(
                radius: 26,
                tint: brown,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                child: _Tape(
                  path: _path!,
                  len: _len,
                  onPlay: _hear,
                  marks: [for (final g in wrong) if (r.at[g] != null) r.at[g]!],
                ),
              ),
            )
          else if (!_asked)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: SoftCard(
                radius: 26,
                child: Row(children: [
                  const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                  const SizedBox(width: 14),
                  Text(tr('جارٍ تجهيز تسجيل تلاوتك…'), style: TextStyle(fontSize: 14, color: soft)),
                ]),
              ),
            ),

          // ---- the count
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SoftCard(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(children: [
                Row(children: [
                  SizedBox(
                    width: 92,
                    height: 92,
                    child: Stack(alignment: Alignment.center, children: [
                      SizedBox(
                        width: 92,
                        height: 92,
                        child: CircularProgressIndicator(value: pct / 100, strokeWidth: 9, strokeCap: StrokeCap.round, color: vColor, backgroundColor: vColor.withValues(alpha: 0.14)),
                      ),
                      Text('${ar(pct)}٪', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: vColor)),
                    ]),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(verdict), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: vColor, height: 1.4)),
                      const SizedBox(height: 4),
                      Text('${tr('قرأت')} ${ar(all)} ${tr('كلمة، منها')} ${ar(ok)} ${tr('صحيحة')}', style: TextStyle(fontSize: 13.5, color: ink.withValues(alpha: 0.8), height: 1.6)),
                      if (!r.done) Text(tr('لم تُكمل الصفحة'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                bar('الحفظ', 100 - ((red + skip) * 100 / math.max(1, all)).ceil(), _cSkip),
                bar('التشكيل', 100 - (tk * 100 / math.max(1, ok + tk)).ceil(), _cTk),
                bar('بلا تذكير', 100 - (hint * 100 / math.max(1, all)).ceil(), _cHint),
                const SizedBox(height: 10),
                Divider(height: 1, color: ink.withValues(alpha: 0.08)),
                const SizedBox(height: 12),
                Row(children: [
                  fact(Sf.timer_outlined, secs > 0 ? _time(_len) : (r.mins > 0 ? '${ar(r.mins)} ${tr('د')}' : '—'), 'مدة التلاوة'),
                  fact(Sf.speed_rounded, secs >= 20 ? ar((all * 60 / secs).round()) : '—', 'كلمة في الدقيقة'),
                  fact(Sf.trending_up_rounded, ar(best), 'أطول وصل صحيح'),
                  fact(Sf.compare_arrows_rounded, ar(r.slips.length), 'انتقال لمتشابه'),
                ]),
              ]),
            ),
          ),

          // ---- where he slipped
          if (wrong.isNotEmpty) ...[
            head('مواضع الخطأ', sub: '${ar(wrong.length)} ${tr('آية')}'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in kinds)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _kind = k.$1);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: _kind == k.$1 ? k.$4 : k.$4.withValues(alpha: dark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('${tr(k.$2)}  ${ar(k.$3)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _kind == k.$1 ? Colors.white : k.$4)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            for (final g in shown)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: SoftCard(
                  radius: 22,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: kGold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                        child: Text('${q.ayahs[g].ref.replaceFirst('سورة ', '')}', style: const TextStyle(fontSize: 12.5, color: kGoldDeep, fontWeight: FontWeight.w800)),
                      ),
                      if ((again[g] ?? 0) >= 2)
                        Container(
                          margin: const EdgeInsetsDirectional.only(start: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                          child: Text('${tr('تكرّر')} ${ar(again[g]!)}', style: TextStyle(fontSize: 11.5, color: Colors.orange.shade900, fontWeight: FontWeight.w800)),
                        ),
                      const Spacer(),
                      if (_path != null && r.at[g] != null)
                        _Chip(icon: Sf.play_arrow_rounded, label: '${tr('صوتك')} ${_time(r.at[g]!)}', color: brown, onTap: () => _hear(r.at[g]!)),
                      const SizedBox(width: 6),
                      _Chip(icon: Sf.volume_up_rounded, label: tr('القارئ'), color: brown, soft: true, onTap: () => hearAyah(context, g)),
                    ]),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(children: [
                        for (final (t, st) in by[g]!)
                          TextSpan(
                            text: '$t ',
                            style: st == 1
                                ? null
                                : st == 0
                                ? TextStyle(color: ink.withValues(alpha: 0.32))
                                : TextStyle(color: _of(st), fontWeight: FontWeight.w700, backgroundColor: _of(st).withValues(alpha: dark ? 0.2 : 0.1)),
                          ),
                      ]),
                      textAlign: TextAlign.start,
                      style: TextStyle(fontFamily: MushafLayout.I.textFamily, fontSize: 21, height: 1.95, color: ink),
                    ),
                  ]),
                ),
              ),
          ],
          if (r.slips.isNotEmpty) ...[
            head('انتقال إلى متشابه'),
            for (final e in r.slips.entries)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: SoftCard(
                  radius: 22,
                  tint: _cAlike,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${tr('موضعك')}: ${q.ayahs[e.key].ref}', style: const TextStyle(fontSize: 12.5, color: kGoldDeep, fontWeight: FontWeight.w800)),
                    Text(q.ayahs[e.key].text, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 19, height: 1.9, color: ink)),
                    Divider(height: 16, color: ink.withValues(alpha: 0.1)),
                    Text('${tr('ذهبت إلى')}: ${q.ayahs[e.value].ref}', style: const TextStyle(fontSize: 12.5, color: _cAlike, fontWeight: FontWeight.w800)),
                    Text(q.ayahs[e.value].text, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 19, height: 1.9, color: ink)),
                  ]),
                ),
              ),
          ],
          if (wrong.isEmpty && r.slips.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
              child: Column(children: [
                const Icon(Sf.check_circle_rounded, size: 40, color: Color(0xFF2E9E5B)),
                const SizedBox(height: 8),
                Text(tr('لم يُسجَّل خطأ في هذا التسميع. بارك الله في حفظك.'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF2E9E5B), fontWeight: FontWeight.w800, fontSize: 15, height: 1.7)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
            child: Text(tr('الحكم آلي وقد يخطئ، فراجع ما لوّنه التطبيق قبل أن تعتمد عليه.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: soft, height: 1.7)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (wrong.isNotEmpty)
              Row(children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context, 'fix'),
                    icon: Icon(Sf.mic_rounded, size: 19, color: brown),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('أعد ما أخطأت فيه'), style: TextStyle(fontWeight: FontWeight.w800, color: brown))),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context, 'review'),
                    icon: Icon(Sf.rule_rounded, size: 19, color: brown),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('راجع أخطائي الآن'), style: TextStyle(fontWeight: FontWeight.w800, color: brown))),
                  ),
                ),
              ]),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size.fromHeight(50)),
                  onPressed: () => Navigator.pop(context, 'again'),
                  icon: const Icon(Sf.restart_alt_rounded, size: 20),
                  label: Text(tr('أعد الصفحة'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size.fromHeight(50)),
                  onPressed: () => Navigator.pop(context, r.next ? 'next' : null),
                  icon: Icon(r.next ? Sf.chevron_left_rounded : Sf.check_rounded, size: 20),
                  label: Text(tr(r.next ? 'الصفحة التالية' : 'تم'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool soft;
  final VoidCallback onTap;
  const _Chip({required this.icon, required this.label, required this.color, required this.onTap, this.soft = false});
  @override
  Widget build(BuildContext context) => Material(
        color: soft ? color.withValues(alpha: isDark(context) ? 0.2 : 0.1) : color,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 12, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 17, color: soft ? color : Colors.white),
              const SizedBox(width: 3),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: soft ? color : Colors.white)),
            ]),
          ),
        ),
      );
}

/// His whole recitation: a round button, a line to go along by the finger, and a mark where each slip is.
class _Tape extends StatefulWidget {
  final String path;
  final int len;
  final List<int> marks;
  final void Function([int? ms]) onPlay;
  const _Tape({required this.path, required this.len, required this.marks, required this.onPlay});
  @override
  State<_Tape> createState() => _TapeState();
}

class _TapeState extends State<_Tape> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final brown = brownOf(context), soft = softInk(context);
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1B1B1D);
    String time(int ms) => '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';
    return ValueListenableBuilder<String?>(
      valueListenable: a.mine,
      builder: (context, now, _) {
        final me = now == widget.path && !a.active;
        return StreamBuilder<Duration>(
          stream: me ? a.player.positionStream : const Stream<Duration>.empty(),
          builder: (context, snap) {
            final all = me ? (a.player.duration?.inMilliseconds ?? widget.len) : widget.len;
            final at = me ? (snap.data?.inMilliseconds ?? 0) : 0;
            final t = all == 0 ? 0.0 : (at / all).clamp(0.0, 1.0);
            final playing = me && a.player.playing;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Material(
                  color: brown,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => playing ? a.player.pause() : widget.onPlay(),
                    child: SizedBox(width: 54, height: 54, child: Icon(playing ? Sf.pause_rounded : Sf.play_arrow_rounded, color: Colors.white, size: 30)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('استمع لتلاوتك'), style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: ink, height: 1.4)),
                    Text('${tr('تسجيلك كاملًا')} • ${time(widget.len)} • ${tr('يبقى على هاتفك فقط')}', style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
                  ]),
                ),
              ]),
              const SizedBox(height: 6),
              // the slips, each where it is in the recording
              if (widget.marks.isNotEmpty && all > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: SizedBox(
                    height: 8,
                    child: LayoutBuilder(
                      builder: (context, box) => Stack(clipBehavior: Clip.none, children: [
                        for (final m in widget.marks)
                          PositionedDirectional(
                            start: (box.maxWidth - 6) * (m / all).clamp(0.0, 1.0),
                            top: 1,
                            child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFD23B30), shape: BoxShape.circle)),
                          ),
                      ]),
                    ),
                  ),
                ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: brown,
                  inactiveTrackColor: brown.withValues(alpha: 0.22),
                  thumbColor: brown,
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                ),
                child: Slider(
                  value: _drag ?? t,
                  onChanged: all > 0 ? (v) => setState(() => _drag = v) : null,
                  onChangeEnd: (v) {
                    final ms = (all * v).round();
                    if (me) {
                      a.player.seek(Duration(milliseconds: ms));
                    } else {
                      widget.onPlay(ms);
                    }
                    setState(() => _drag = null);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(time(at), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
                  Text(time(all), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
                ]),
              ),
            ]);
          },
        );
      },
    );
  }
}
