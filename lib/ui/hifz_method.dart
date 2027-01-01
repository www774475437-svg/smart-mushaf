import 'dart:async';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/day_store.dart';
import '../services/notify.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart' show softInk;
import 'common.dart';
import 'mushaf_lines.dart';
import 'reader.dart' show PaperEdge;
import 'tasmee.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;
const _red = Color(0xFFC62828);

/// Words of the Prophet ﷺ and of the scholars on memorizing, each with its source as it is cited.
const kHifzAdvice = <(String, String, String)>[
  ('تعاهدوا القرآن، فوالذي نفسي بيده لهو أشدُّ تفصِّيًا من الإبل في عُقُلها.', 'النبي ﷺ', 'متفق عليه: البخاري (5033) ومسلم (791)'),
  ('إنما مَثَلُ صاحب القرآن كمَثَل صاحب الإبل المعقَّلة، إن عاهد عليها أمسكها، وإن أطلقها ذهبت.', 'النبي ﷺ', 'متفق عليه: البخاري (5031) ومسلم (789)'),
  ('الماهر بالقرآن مع السَّفَرة الكرام البررة، والذي يقرأ القرآن ويتتعتع فيه وهو عليه شاقٌّ له أجران.', 'النبي ﷺ', 'رواه مسلم (798)'),
  ('يقال لصاحب القرآن: اقرأ وارتقِ ورتِّل كما كنت ترتِّل في الدنيا، فإن منزلك عند آخر آية تقرؤها.', 'النبي ﷺ', 'رواه أبو داود (1464) والترمذي (2914)'),
  ('خيركم من تعلَّم القرآن وعلَّمه.', 'النبي ﷺ', 'رواه البخاري (5027)'),
  ('أحبُّ الأعمال إلى الله أدومها وإن قلَّ.', 'النبي ﷺ', 'متفق عليه: البخاري (6464) ومسلم (783)'),
  ('إنما يُذهِب العلمَ النسيانُ وتركُ المذاكرة.', 'الإمام الزهري', 'جامع بيان العلم وفضله لابن عبد البر'),
  ('قال علي بن خشرم: سألتُ وكيعًا عن دواء الحفظ، فقال: تركُ المعاصي، ما جرَّبتُ مثله للحفظ.', 'وكيع بن الجراح', 'تهذيب التهذيب لابن حجر، ترجمة وكيع'),
  ('إنما يحفظ الرجل على قدر نيَّته.', 'ابن عباس رضي الله عنهما', 'الجامع لأخلاق الراوي وآداب السامع للخطيب البغدادي'),
  ('تعاهَدْ علمك من وقت إلى آخر؛ فإن عدم التعاهد عنوان الذهاب للعلم مهما كان.', 'الشيخ بكر بن عبد الله أبو زيد', 'حلية طالب العلم'),
  ('شكوتُ إلى وكيعٍ سوءَ حفظي، فأرشدني إلى ترك المعاصي. وأخبرني بأن العلم نورٌ، ونورُ الله لا يُهدى لعاصي.', 'يُنسب إلى الإمام الشافعي', 'ديوان الإمام الشافعي'),
];

/// One card of advice, a different one each day.
class AdviceCard extends StatelessWidget {
  const AdviceCard({super.key});
  @override
  Widget build(BuildContext context) {
    final a = kHifzAdvice[(dayKey() + DateTime.now().day) % kHifzAdvice.length];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: kGold.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Sf.format_quote_rounded, color: kGoldDeep, size: 22),
        Text(a.$1, style: const TextStyle(fontSize: 16.5, height: 1.95, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
        Text(a.$3, style: const TextStyle(fontSize: 11.5)),
      ]),
    );
  }
}

/// The guided way to memorize one portion: read, listen, repeat, be examined by the app, rest
/// three hours, then recite it from memory. No moving on while the mistakes are more than a few.
class HifzMethodScreen extends StatefulWidget {
  const HifzMethodScreen({super.key});
  @override
  State<HifzMethodScreen> createState() => _HifzMethodScreenState();
}

class _HifzMethodScreenState extends State<HifzMethodScreen> {
  DayStore get ds => DayStore.I;
  QuranData get q => QuranData.I;
  Timer? _tick;
  bool hideText = false;

  /// While the text is hidden: the words he touched to look at, by their page (told to the page as hints).
  final Map<int, Map<String, int>> _peeked = {};

  // listening: one of the five recitations, the page following the reciter
  String _rec = kHifzReciters.first.id;
  bool _playing = false;
  int _heard = -1;

  Reciter get _reciter => kHifzReciters.firstWhere((e) => e.id == _rec, orElse: () => kHifzReciters.first);

  void _play(int from, int to) {
    _playing = true;
    _heard = -1;
    AudioCtl.I.playRange(from, to, reciter: _reciter);
  }

  void _stopPlay() {
    _playing = false;
    AudioCtl.I.stop();
  }

  void _onAudio() {
    final a = AudioCtl.I;
    if (a.active && a.currentG != null) {
      _heard = a.currentG!;
    } else if (!a.active && _playing) {
      // a continuous recitation ends with its surah: go on when the portion crosses into the next
      final to = _i('to');
      final h = _heard;
      if (s != null && h >= 0 && h < to && q.ayahs[h].a >= q.surahCount[q.ayahs[h].s]) {
        _heard = -1;
        AudioCtl.I.playRange(h + 1, to, reciter: _reciter);
      } else {
        _playing = false;
      }
    }
    if (mounted) setState(() {});
  }

  // choosing the portion
  late final _page = TextEditingController(text: '${UserStore.I.lastPage.clamp(1, 604)}');
  int part = 0; // 0 whole page, 1 first half, 2 second half, 3 from an ayah to an ayah
  final _fromA = TextEditingController(), _toA = TextEditingController();

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
    ds.load().then((_) {
      if (mounted) setState(() {});
    });
    SharedPreferences.getInstance().then((p) => p.getString('hifzRec')).then((v) {
      if (v != null && mounted && kHifzReciters.any((e) => e.id == v)) setState(() => _rec = v);
    });
    AudioCtl.I.addListener(_onAudio);
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    AudioCtl.I.removeListener(_onAudio);
    if (_playing) AudioCtl.I.stop();
    _page.dispose();
    _fromA.dispose();
    _toA.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get s => ds.hifz;
  int _i(String k, [int d = 0]) => (s?[k] as num?)?.toInt() ?? d;
  void _put(String k, Object v) {
    s![k] = v;
    ds.save();
    if (mounted) setState(() {});
  }

  Map<String, dynamic>? get _prev => ds.hifzDone.isEmpty ? null : ds.hifzDone.last;

  void _start() {
    final p = (int.tryParse(_page.text.trim()) ?? 0).clamp(1, 604);
    final ids = q.pageAyahs[p];
    if (ids.isEmpty) return;
    var from = ids.first, to = ids.last;
    final half = (ids.length / 2).ceil();
    if (part == 1 && ids.length > 1) to = ids[half - 1];
    if (part == 2 && ids.length > 1) from = ids[half];
    if (part == 3) {
      final a = int.tryParse(_fromA.text.trim()), b = int.tryParse(_toA.text.trim());
      final s0 = q.ayahs[ids.first].s;
      int? find(int? n) {
        if (n == null) return null;
        for (final g in ids) {
          if (q.ayahs[g].a == n && q.ayahs[g].s >= s0) return g;
        }
        return null;
      }

      final fa = find(a), fb = find(b);
      if (fa == null || fb == null || fb < fa) {
        toast(context, tr('ليس في هذه الصفحة: اكتب رقم آيتين من الصفحة نفسها'));
        return;
      }
      from = fa;
      to = fb;
    }
    final prev = _prev;
    ds.hifz = {
      'page': p,
      'from': from,
      'to': to,
      't0': _now(),
      // with a page before it: yesterday's page is recited first, then the two are joined
      'step': prev == null ? 2 : 0,
      'reads': 0,
      'listens': 0,
      'reps': 0,
      'repT': 20,
      'tries': 0,
    };
    ds.save();
    setState(() {});
  }

  Future<int?> _tasmee(int from, int to, String name) async {
    final t = _now();
    await AudioCtl.I.stop();
    if (!mounted) return null;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: q.ayahs[from].page, fromG: from, toG: to, rangeName: name)));
    final r = TasmeeScreen.lastResult;
    if (r == null || r.$3 < t || r.$1 + r.$2 < 3) return null;
    return (r.$1 * 100 / (r.$1 + r.$2)).round();
  }

  /// The words he missed in this portion since he began it.
  List<String> _missed() {
    final from = _i('from'), to = _i('to'), t0 = _i('t0');
    return [
      for (final m in UserStore.I.mistakes)
        if (m.g >= from && m.g <= to && m.time >= t0) ...m.missing
    ];
  }

  Future<void> _exam({required bool second}) async {
    final pct = await _tasmee(_i('from'), _i('to'), 'طريقة الحفظ');
    if (pct == null || !mounted) {
      if (mounted) toast(context, tr('لم يكتمل التسميع، أعده حتى آخر المقطع'));
      return;
    }
    s!['tries'] = _i('tries') + 1;
    if (!second) {
      s!['pct1'] = pct;
      if (pct >= 95) {
        final due = DateTime.now().add(const Duration(hours: 3));
        s!['due'] = due.millisecondsSinceEpoch;
        s!['step'] = 6;
        Notify.once(321, due, 'حان وقت التأكد من حفظك', 'مضت ثلاث ساعات. سمِّع ${_name()} غيبًا لتثبّته.');
        if (ds.items.contains('hifz')) ds.setDone('hifz', true);
      } else {
        // not yet: ten more repetitions, then the app listens again
        s!['reps'] = 0;
        s!['repT'] = 10;
        s!['step'] = 4;
        s!['again'] = true;
      }
    } else {
      s!['pct2'] = pct;
      s!['step'] = pct >= 95 ? 8 : 7;
      if (pct < 95) {
        s!['reps'] = 0;
        s!['repT'] = 10;
      }
    }
    ds.save();
    setState(() {});
  }

  void _finish() {
    final d = Map<String, dynamic>.from(s!);
    d['at'] = _now();
    d['mins'] = ((_now() - _i('t0')) / 60000).round();
    ds.hifzDone.add(d);
    ds.hifz = null;
    Notify.drop(321);
    ds.save();
    setState(() {});
  }

  String _name() {
    final a = q.ayahs[_i('from')], b = q.ayahs[_i('to')];
    return 'صفحة ${ar(_i('page'))} • ${surahName(a.s)} ${ar(a.a)}–${ar(b.a)}';
  }

  // ───────────── pieces ─────────────

  /// The portion as it is in the mushaf: the very page, edge to edge, the ayah being recited lit.
  Widget _text(int from, int to) {
    final cs = Theme.of(context).colorScheme;
    final p1 = q.ayahs[from].page, p2 = q.ayahs[to].page;
    final lay = MushafLayout.I;
    if (lay.pages.length < p2) {
      if (hideText) {
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          padding: const EdgeInsets.symmetric(vertical: 46, horizontal: 16),
          decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(12)),
          child: Text(tr('النص مخفيّ • كرّر من حفظك'), textAlign: TextAlign.center),
        );
      }
      final sb = StringBuffer();
      for (var g = from; g <= to; g++) {
        sb.write('${q.ayahs[g].text} ﴿${ar(q.ayahs[g].a)}﴾ ');
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Text(sb.toString(), textAlign: TextAlign.justify, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 23, height: 2.1)),
      );
    }
    final w = MediaQuery.sizeOf(context).width;
    return Column(children: [
      for (var p = p1; p <= p2; p++)
        // the very page of reciting (asked 2027-01-01): with the text hidden its words are covered in their own
        // places, as in the test, and a touch on a word shows it to him
        SizedBox(
          height: w * 1.46,
          child: PaperEdge(
            page: p,
            child: MushafLinesPage(
              key: ValueKey('h$p'),
              page: p,
              showInfo: false,
              onLongPress: (_) {},
              recite: hideText ? {...?_peeked[p]} : null,
              onWordTap: hideText ? (key, _) => setState(() => (_peeked[p] ??= {})[key] = 3) : null,
            ),
          ),
        ),
    ]);
  }

  /// The five recitations, and the playing itself.
  Widget _listen(int from, int to) {
    final cs = Theme.of(context).colorScheme;
    final on = _playing && AudioCtl.I.active;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('القارئ'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
        const SizedBox(height: 6),
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kHifzReciters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final r = kHifzReciters[i];
              final sel = r.id == _rec;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() => _rec = r.id);
                  SharedPreferences.getInstance().then((p) => p.setString('hifzRec', r.id));
                  if (on) _play(AudioCtl.I.currentG ?? from, to);
                },
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: sel ? kEmerald.withValues(alpha: 0.10) : Colors.transparent,
                    border: Border.all(color: sel ? kEmerald : cs.outlineVariant, width: sel ? 1.6 : 1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('${r.name} (${r.sub})', style: TextStyle(fontSize: 13.5, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? kEmerald : cs.onSurface)),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  /// A wide square-cornered button with its count: each press is one time done.
  Widget _counter(String label, String key, int target, {VoidCallback? onDone}) {
    final n = _i(key);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(children: [
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (n / target).clamp(0, 1).toDouble(), minHeight: 7)),
        const SizedBox(height: 10),
        _btn('${tr(label)}   ${ar(n)} ${tr('من')} ${ar(target)}', Sf.add_task_rounded, () {
          final v = n + 1;
          _put(key, v);
          if (v >= target) onDone?.call();
        }, tall: true),
      ]),
    );
  }

  /// Under the page and always at hand (asked 2027-01-01, «تكون في الأسفل»): whether the text is hidden, how many
  /// times (where he chooses it), and the count itself.
  Widget _repPanel() {
    final step = _i('step');
    final pick = step == 4 && s!['again'] != true;
    final target = _i('repT', step == 4 ? 20 : 10);
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)))),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 2, 12, 0),
              child: Row(children: [
                Text(tr('أخفِ النص'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                const SizedBox(width: 4),
                Switch(
                    value: hideText,
                    onChanged: (v) => setState(() {
                          hideText = v;
                          _peeked.clear();
                        })),
                const SizedBox(width: 8),
                Expanded(
                  child: pick
                      ? Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Pills<int>(values: const [15, 20, 30, 40], selected: target, label: ar, onChanged: (v) => _put('repT', v)),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ]),
            ),
            _counter('كرّرتُه', 'reps', target, onDone: step == 4 ? () => _put('step', 5) : null),
          ]),
        ),
      ),
    );
  }

  Widget _stepHead(int n, String title, String note) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: kGoldDeep, borderRadius: BorderRadius.circular(7)),
            child: Text(ar(n), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(tr(note), style: const TextStyle(fontSize: 13, height: 1.6)),
            ]),
          ),
        ]),
      );

  /// The buttons of this page: clear, with a firm emerald line, the weight in the words.
  Widget _btn(String text, IconData icon, VoidCallback onTap, {bool tall = false, bool soft = false}) =>
      SoftButton(label: text, icon: icon, onTap: onTap, soft: soft, height: tall ? 60 : 54);

  Widget _wide(String label, IconData icon, VoidCallback onTap, {Color color = kEmerald, bool outline = false}) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: _btn(tr(label), icon, onTap, soft: outline));

  Widget _skip(int to) => Center(child: TextButton(onPressed: () => _put('step', to), child: Text(tr('تخطَّ هذه الخطوة'), style: const TextStyle(fontSize: 12.5))));

  // ───────────── the choosing page ─────────────

  Widget _choose() {
    final done = ds.hifzDone;
    final five = done.length >= 5 && done.length % 5 == 0 && done.last['five'] != true;
    final week = ds.week;
    final friday = DateTime.now().weekday == DateTime.friday && week.length > 1;
    return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
      const AdviceCard(),
      if (five)
        _banner('أتممتَ خمس صفحات', 'سمِّعها الآن متصلة مرة واحدة قبل أن تزيد عليها.', Sf.layers_rounded, () async {
          final l = done.sublist(done.length - 5);
          await _tasmee((l.first['from'] as num).toInt(), (l.last['to'] as num).toInt(), 'خمس صفحات متصلة');
          done.last['five'] = true;
          ds.save();
          if (mounted) setState(() {});
        }),
      if (friday)
        _banner('محفوظ الأسبوع', 'اليوم الجمعة: سمِّع كل ما حفظته هذا الأسبوع دفعة واحدة.', Sf.event_repeat_rounded,
            () => _tasmee((week.first['from'] as num).toInt(), (week.last['to'] as num).toInt(), 'محفوظ الأسبوع')),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
        child: Text(tr('ماذا تحفظ اليوم؟'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _page, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('رقم الصفحة'), border: const OutlineInputBorder())),
          const SizedBox(height: 12),
          Pills<int>(
              values: const [0, 1, 2, 3],
              selected: part,
              label: (v) => tr(const ['الصفحة كاملة', 'نصفها الأول', 'نصفها الثاني', 'من آية إلى آية'][v]),
              onChanged: (v) => setState(() => part = v)),
          if (part == 3)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(children: [
                Expanded(child: TextField(controller: _fromA, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('من الآية'), border: const OutlineInputBorder()))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _toA, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('إلى الآية'), border: const OutlineInputBorder()))),
              ]),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
        child: Text(tr('الطريقة'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
      ),
      for (final (i, t) in const [
        'تراجع حفظ الأمس وتربطه بالجديد',
        'تقرأ المقطع نظرًا عشر مرات',
        'تسمعه مرتين بصوت مرتَّل',
        'تكرّره عشرين مرة',
        'يسمّع لك التطبيق ويريك نسبة حفظك',
        'ترتاح ثلاث ساعات ثم تسمّعه غيبًا',
      ].indexed)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 3, 20, 3),
          child: Row(children: [
            Text('${ar(i + 1)}.', style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
            const SizedBox(width: 8),
            Expanded(child: Text(tr(t), style: const TextStyle(height: 1.6))),
          ]),
        ),
      const SizedBox(height: 8),
      _wide('ابدأ الحفظ', Sf.play_arrow_rounded, _start),
      if (done.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
          child: Text('${tr('ما حفظته بهذه الطريقة')} • ${ar(done.length)}', style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
        ),
        for (final d in done.reversed.take(12))
          ListTile(
            dense: true,
            leading: const Icon(Sf.check_box_rounded, color: kEmerald),
            title: Text('${tr('صفحة')} ${ar((d['page'] as num).toInt())} • ${surahName(q.ayahs[(d['from'] as num).toInt()].s)}'),
            subtitle: Text(
                '${tr('كرّرها')} ${ar(((d['reps'] as num?)?.toInt() ?? 0) + ((d['reads'] as num?)?.toInt() ?? 0))} ${tr('مرة')} • ${ar((d['mins'] as num?)?.toInt() ?? 0)} ${tr('دقيقة')} • ${tr('الحفظ')} ${ar((d['pct2'] as num?)?.toInt() ?? 0)}٪',
                style: const TextStyle(fontSize: 12)),
            trailing: IconButton(
                tooltip: tr('سمِّعها'),
                icon: const Icon(Sf.mic_none_rounded),
                onPressed: () => _tasmee((d['from'] as num).toInt(), (d['to'] as num).toInt(), 'مراجعة')),
          ),
      ],
    ]);
  }

  Widget _banner(String t, String sub, IconData i, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Material(
          color: kEmerald.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Icon(i, color: kEmerald),
            title: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(tr(sub), style: const TextStyle(fontSize: 12.5, height: 1.5)),
            trailing: const Icon(Sf.mic_rounded, color: kEmerald),
            onTap: onTap,
          ),
        ),
      );

  // ───────────── the steps ─────────────

  List<Widget> _steps() {
    final from = _i('from'), to = _i('to'), step = _i('step');
    final prev = _prev;
    switch (step) {
      case 0:
        final pf = (prev!['from'] as num).toInt(), pt = (prev['to'] as num).toInt();
        return [
          _stepHead(1, 'راجع حفظ الأمس', 'لا جديد قبل تثبيت القديم. سمِّع صفحة ${ar((prev['page'] as num).toInt())} على التطبيق.'),
          _wide('سمِّع حفظ الأمس', Sf.mic_rounded, () async {
            final pct = await _tasmee(pf, pt, 'حفظ الأمس');
            if (pct == null) return;
            if (pct >= 90) {
              _put('step', 1);
            } else if (mounted) {
              toast(context, 'حفظ الأمس يحتاج تثبيتًا (${ar(pct)}٪). كرّره ثم سمِّعه مرة أخرى');
            }
          }),
          _skip(1),
        ];
      case 1:
        // the join: the last two ayahs of the old page with the first of the new
        final pt = (prev!['to'] as num).toInt();
        final a = (pt - 1).clamp((prev['from'] as num).toInt(), pt), b = from;
        return [
          _stepHead(2, 'اربط الصفحتين', 'كرِّر آخر ما حفظته أمس مع أول الجديد خمس عشرة مرة، ثم سمِّعه.'),
          _text(a, b),
          _counter('كرّرتُ الربط', 'link', 15),
          _wide('سمِّع الربط', Sf.mic_rounded, () async {
            final pct = await _tasmee(a, b, 'ربط الصفحتين');
            if (pct != null && pct >= 90) {
              _put('step', 2);
            } else if (pct != null && mounted) {
              toast(context, 'أعد الربط: ${ar(pct)}٪');
            }
          }, outline: _i('link') < 15),
          _skip(2),
        ];
      case 2:
        return [
          _stepHead(prev == null ? 1 : 3, 'اقرأه نظرًا عشر مرات', 'اقرأ بصوت مسموع وعينك على المصحف، واضغط بعد كل مرة.'),
          _text(from, to),
          _counter('قرأتُه', 'reads', 10, onDone: () => _put('step', 3)),
        ];
      case 3:
        return [
          _stepHead(prev == null ? 2 : 4, 'استمع إليه مرتين', 'بصوت مرتَّل، وتابع بعينك مواضع الوقف والمدّ.'),
          _listen(from, to),
          _text(from, to),
          _wide(_playing && AudioCtl.I.active ? 'أوقف التلاوة' : 'شغِّل التلاوة', _playing && AudioCtl.I.active ? Sf.stop_rounded : Sf.play_arrow_rounded,
              () => _playing && AudioCtl.I.active ? _stopPlay() : _play(from, to)),
          _counter('سمعتُه', 'listens', 2, onDone: () {
            _stopPlay();
            _put('step', 4);
          }),
        ];
      case 4:
        return [
          _stepHead(prev == null ? 3 : 5, s!['again'] == true ? 'كرِّر أكثر' : 'كرِّره من حفظك',
              s!['again'] == true ? 'نسبة حفظك ${ar(_i('pct1'))}٪، وما زالت الأخطاء كثيرة. كرِّره عشر مرات ثم سمِّع.' : 'انظر إن احتجت، ثم أخفِ النص وكرِّر حتى يثبت.'),
          if (hideText) Padding(padding: const EdgeInsets.fromLTRB(18, 2, 18, 0), child: Text(tr('الكلمات مغطّاة في أماكنها كما في التسميع. المس كلمةً لتراها.'), style: TextStyle(fontSize: 12, color: softInk(context), height: 1.6))),
          _text(from, to),
        ];
      case 5:
        return [
          _stepHead(prev == null ? 4 : 6, 'سمِّع على التطبيق', 'يسمعك التطبيق ويحسب نسبة حفظك. لا تنتقل حتى تقلّ الأخطاء جدًّا.'),
          _wide('ابدأ التسميع', Sf.mic_rounded, () => _exam(second: false)),
          Center(child: TextButton(onPressed: () => _put('step', 4), child: Text(tr('أريد أن أكرّر أكثر أولًا')))),
        ];
      case 6:
        final left = _i('due') - _now();
        final mins = (left / 60000).ceil();
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: kEmerald.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                const Icon(Sf.verified_rounded, color: kEmerald, size: 42),
                const SizedBox(height: 6),
                Text('${tr('ما شاء الله، حفظك ممتاز')} • ${ar(_i('pct1'))}٪', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                    left > 0
                        ? '${tr('استرح الآن، وارجع بعد')} ${mins >= 60 ? '${ar(mins ~/ 60)} ${tr('س')} ${ar(mins % 60)} ${tr('د')}' : '${ar(mins)} ${tr('د')}'} ${tr('لتتأكد من حفظك. سيذكّرك التطبيق.')}'
                        : tr('مضت ثلاث ساعات. سمِّعه الآن غيبًا لتتأكد من حفظك.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(height: 1.8)),
              ]),
            ),
          ),
          _wide(left > 0 ? 'سمِّعه غيبًا (الأفضل بعد انتهاء الاستراحة)' : 'سمِّعه غيبًا الآن', Sf.mic_rounded, () => _exam(second: true), outline: left > 0),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
            child: Text(tr('في هذا التسميع: إن وقفتَ لتتذكّر فلا بأس، وإن رجعتَ فأعدتَ الكلمة صحيحة لم تُحسب عليك.'), style: const TextStyle(fontSize: 12.5, height: 1.7)),
          ),
        ];
      case 7:
        final miss = _missed();
        return [
          _stepHead(prev == null ? 6 : 8, 'ثبِّته أكثر', 'نسبة حفظك بعد الاستراحة ${ar(_i('pct2'))}٪. كرِّره عشر مرات ثم سمِّعه مرة أخرى.'),
          if (miss.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Text('${tr('تعثّرتَ في')}: ${miss.toSet().take(14).join(' ، ')}', style: TextStyle(fontFamily: quranFont(), fontSize: 18, height: 1.9, color: _red)),
            ),
          _text(from, to),
          _wide('سمِّعه غيبًا', Sf.mic_rounded, () => _exam(second: true), outline: _i('reps') < _i('repT', 10)),
        ];
      default:
        final miss = _missed().toSet().toList();
        final mins = ((_now() - _i('t0')) / 60000).round();
        Widget stat(String t, String v) => Expanded(
              child: Container(
                margin: const EdgeInsets.all(4),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(10)),
                child: Column(children: [
                  Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: kEmerald)),
                  Text(tr(t), style: const TextStyle(fontSize: 11.5)),
                ]),
              ),
            );
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            child: Text(tr('تمّ حفظ المقطع بحمد الله'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              stat('الحفظ', '${ar(_i('pct2'))}٪'),
              stat('مرات التكرار', ar(_i('reps') + _i('reads'))),
              stat('الوقت', '${ar(mins)} ${tr('د')}'),
              stat('مرات التسميع', ar(_i('tries'))),
            ]),
          ),
          if (miss.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('راجع هذه المواضع غدًا قبل الجديد'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
                Text(miss.take(16).join(' ، '), style: TextStyle(fontFamily: quranFont(), fontSize: 18, height: 1.9, color: _red)),
              ]),
            ),
          _SelfQuiz(from: from, to: to),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Text(tr('ماذا بعد؟ غدًا تسمّع هذا المقطع أولًا، ثم تربطه بالصفحة التي بعده، ثم تحفظ الجديد.'), style: const TextStyle(height: 1.8)),
          ),
          _wide('أنهِ وسجِّله في محفوظي', Sf.check_rounded, _finish),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = s != null;
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(active ? _name() : tr('طريقة الحفظ'), style: const TextStyle(fontSize: 17)),
        actions: [
          if (active)
            BarIcon(
                tooltip: tr('اترك هذا المقطع'),
                icon: const Icon(Sf.close_rounded),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => GlassDialog(
                      title: Text(tr('ترك هذا المقطع؟')),
                      content: Text(tr('يُمحى ما عددتَه فيه، وتختار مقطعًا آخر.')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('إلغاء'))),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('اتركه'))),
                      ],
                    ),
                  );
                  if (ok == true) {
                    ds.hifz = null;
                    Notify.drop(321);
                    ds.save();
                    setState(() {});
                  }
                }),
        ],
      ),
      body: !ds.loaded
          ? const Center(child: CircularProgressIndicator())
          : active
              ? ListView(padding: const EdgeInsets.only(bottom: 40), children: _steps())
              : _choose(),
      bottomNavigationBar: ds.loaded && active && (_i('step') == 4 || _i('step') == 7) ? _repPanel() : null,
    );
  }
}

/// After the page: three places to try oneself at. He says what follows, then looks.
class _SelfQuiz extends StatefulWidget {
  final int from, to;
  const _SelfQuiz({required this.from, required this.to});
  @override
  State<_SelfQuiz> createState() => _SelfQuizState();
}

class _SelfQuizState extends State<_SelfQuiz> {
  final Set<int> open = {};
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final n = widget.to - widget.from;
    if (n < 1) return const SizedBox.shrink();
    // the last ayah of the mushaf has none after it (asking for it used to break the page)
    final picks = <int>{widget.from, widget.from + n ~/ 2, widget.to - 1}.where((g) => g < widget.to && g + 1 < q.ayahs.length).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('اسأل نفسك: ما الآية التي بعدها؟'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
        for (final g in picks)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${q.ayahs[g].text} ﴿${ar(q.ayahs[g].a)}﴾', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 19, height: 1.9)),
              if (open.contains(g))
                Text('${q.ayahs[g + 1].text} ﴿${ar(q.ayahs[g + 1].a)}﴾',
                    textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 19, height: 1.9, color: kEmerald))
              else
                Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(onPressed: () => setState(() => open.add(g)), child: Text(tr('أظهر الجواب')))),
            ]),
          ),
      ]),
    );
  }
}
