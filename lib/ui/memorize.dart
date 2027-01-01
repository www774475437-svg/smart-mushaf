import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../services/mic_once.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/mistake_clips.dart';
import '../services/offline_asr.dart';
import 'hifz_voice.dart';
import 'voice_kit.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'quiz.dart';
import 'reader.dart';
import 'tasmee.dart';
import '../services/settings.dart';

/// Matches the recited words to the expected words (longest common subsequence).
List<bool> matchWords(List<String> expected, List<String> heard) {
  final n = expected.length, m = heard.length;
  final dp = List.generate(n + 1, (_) => List.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = expected[i] == heard[j] ? dp[i + 1][j + 1] + 1 : (dp[i + 1][j] > dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final out = List.filled(n, false);
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (expected[i] == heard[j]) {
      out[i] = true;
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return out;
}

class MemorizeScreen extends StatefulWidget {
  /// The tab shown first: 0 reciting by voice, 1 the hiding test, 2 the mistakes.
  final int tab;
  const MemorizeScreen({super.key, this.tab = 0});
  @override
  State<MemorizeScreen> createState() => _MemorizeScreenState();
}

class _MemorizeScreenState extends State<MemorizeScreen> {
  int s = 1, from = 1, to = 7;
  late int _tab = widget.tab.clamp(0, 2);

  void _setSurah(int v) {
    setState(() {
      s = v;
      from = 1;
      to = QuranData.I.surahCount[v];
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final n = q.surahCount[s];
    return Scaffold(
        appBar: GlassAppBar(title: Text(tr('الحفظ والتسميع'))),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
            child: LensTabs(
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
              items: [(null, tr('التسميع بالصوت')), (null, tr('اختبار الإخفاء')), (null, tr('أخطائي'))],
            ),
          ),
          Expanded(
              child: IndexedStack(
          index: _tab,
          children: [
            _withPicker(
              n,
              icon: Sf.mic_rounded,
              title: tr('سمّع حفظك بصوتك'),
              text: tr('اقرأ الآيات من حفظك، والتطبيق يُظهر الكلمات الصحيحة بالأخضر، وينبّهك على الكلمات التي أخطأت فيها أو نسيتها، ويحفظها في «أخطائي» لتراجعها.'),
              button: tr('ابدأ التسميع'),
              // the whole page of the mushaf first; «آية آية» is one press away, at its head
              onStart: (fromG, toG) => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => TasmeeScreen(page: QuranData.I.ayahs[fromG].page, fromG: fromG, toG: toG, rangeName: _rangeName(), verseTabs: true))),
            ),
            _withPicker(
              n,
              icon: Sf.visibility_off_rounded,
              title: tr('اختبار الإخفاء'),
              text: tr('تُخفى كلمات الآيات، فتقرأها من حفظك ثم تضغط على الكلمة لتتأكد. ويمكنك تسجيل الآية التي أخطأت فيها.'),
              button: tr('ابدأ الاختبار'),
              onStart: (fromG, toG) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HideTestScreen(fromG: fromG, toG: toG))),
            ),
            const _MistakesTab(),
          ],
        )),
        ]),
    );
  }

  /// What is recited, said the way the head of the reciting page says it.
  String _rangeName() {
    final n = QuranData.I.surahCount[s];
    return from == 1 && to == n ? 'سورة ${surahName(s)}' : 'سورة ${surahName(s)} ${ar(from)}–${ar(to)}';
  }

  /// One of the two first tabs: a dark head that says what the tab does, holds the choice of the
  /// passage (the surah, from which ayah to which) and the one press that begins.
  Widget _withPicker(int n,
      {required IconData icon, required String title, required String text, required String button, required void Function(int fromG, int toG) onStart}) {
    final q = QuranData.I;
    final fromG = q.gOf(s, from), toG = q.gOf(s, to);
    final count = to - from + 1;
    final p1 = q.ayahs[fromG].page, p2 = q.ayahs[toG].page;
    final white = TextStyle(color: paneInk(context), fontSize: 16.5, fontWeight: FontWeight.w800);
    return ListView(
      padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 10),
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([UserStore.I, AppSettings.I]),
          builder: (context, _) {
            final due = AppSettings.I.smartReview ? UserStore.I.dueReviews : const <int>[];
            if (due.isEmpty) return const SizedBox.shrink();
            return GroupCard(title: tr('مراجعة اليوم'), children: [
              for (final d in due.take(6))
                ListTile(
                  leading: const IconSquare(Sf.event_repeat_rounded, Color(0xFF2E7D32)),
                  title: Text('راجع سورة ${surahName(d)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('سمّعها ثم اختر النتيجة')),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.surahPage(d)))),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: tr('بلا أخطاء'),
                        icon: const Icon(Sf.check_circle_rounded, color: Color(0xFF2E7D32)),
                        onPressed: () => UserStore.I.reviewed(d, true),
                      ),
                      IconButton(
                        tooltip: tr('أخطأت'),
                        icon: const Icon(Sf.cancel_rounded, color: Colors.red),
                        onPressed: () => UserStore.I.reviewed(d, false),
                      ),
                    ],
                  ),
                ),
            ]);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: DarkHead(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: paneTone(context).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                  child: Icon(icon, color: paneTone(context), size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: TextStyle(color: paneInk(context), fontSize: 19, fontWeight: FontWeight.w800, height: 1.4))),
              ]),
              const SizedBox(height: 10),
              Text(text, style: TextStyle(color: paneInk(context).withValues(alpha: 0.72), fontSize: 13.5, height: 1.8)),
              const SizedBox(height: 14),
              DarkField(
                label: tr('السورة'),
                child: GlassPick<int>(
                  wide: true,
                  ink: paneInk(context),
                  style: white,
                  value: s,
                  items: [for (var i = 1; i <= 114; i++) (i, '${ar(i)}. ${surahName(i)}')],
                  onChanged: _setSurah,
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: DarkField(
                    label: tr('من الآية'),
                    child: GlassPick<int>(
                      wide: true,
                      ink: paneInk(context),
                      style: white,
                      value: from,
                      items: [for (var i = 1; i <= n; i++) (i, ar(i))],
                      onChanged: (v) => setState(() {
                        from = v;
                        if (to < from) to = from;
                      }),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DarkField(
                    label: tr('إلى الآية'),
                    child: GlassPick<int>(
                      wide: true,
                      ink: paneInk(context),
                      style: white,
                      value: to,
                      items: [for (var i = from; i <= n; i++) (i, ar(i))],
                      onChanged: (v) => setState(() => to = v),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                  '${ar(count)} ${count > 10 ? 'آية' : (count > 2 ? 'آيات' : 'آية')} • ${p1 == p2 ? 'صفحة ${ar(p1)}' : 'الصفحات ${ar(p1)}–${ar(p2)}'}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: paneTone(context), fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              GoldButton(label: button, icon: icon, onTap: () => onStart(fromG, toG)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
          child: SoftButton(
            soft: true,
            icon: Sf.menu_book_rounded,
            label: tr('سمِّع داخل صفحة المصحف'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.at(s, from).page))),
          ),
        ),
        ListenableBuilder(
          listenable: UserStore.I,
          builder: (context, _) {
            final mem = UserStore.I.memorized.contains(s);
            return GroupCard(children: [
              SwitchListTile(
                secondary: const IconSquare(Sf.verified_rounded, Color(0xFF2E7D32)),
                title: Text('أتممت حفظ سورة ${surahName(s)}'),
                subtitle: Text('السور المحفوظة: ${ar(UserStore.I.memorized.length)} من ${ar(114)}'),
                value: mem,
                onChanged: (_) => UserStore.I.toggleMemorized(s),
              ),
            ]);
          },
        ),
      ],
    );
  }
}

const List<(int, String, int)> _kinds = [
  (1, 'ترك أو تبديل', 0xFFC62828),
  (8, 'تخطّي الآية', 0xFF6A4BC4),
  (2, 'تذكير', 0xFFB07A00),
  (4, 'تشكيل', 0xFF1565C0),
  (16, 'متشابه', 0xFF00796B),
];

/// The same kinds for the page of «أخطائي» in «سمّع», which shows them from outside.
const List<(int, String, int)> kMistakeKinds = _kinds;

/// «أخطائي»: how many there are and the ways to go over them on top, a filter by the kind of mistake,
/// then the ayahs under their surahs, each with its own three actions.
class _MistakesTab extends StatefulWidget {
  const _MistakesTab();
  @override
  State<_MistakesTab> createState() => _MistakesTabState();
}

class _MistakesTabState extends State<_MistakesTab> {
  int _kind = 0; // 0 shows all

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([UserStore.I, MistakeClips.I]),
      builder: (context, _) {
        final all = UserStore.I.mistakes;
        final q = QuranData.I;
        // by his own voice and the app's own model where the phone has it; the older way elsewhere
        Widget voice(List<int> gs) => OfflineAsr.supported ? VoiceQuizScreen(mistakes: gs) : VoiceTestScreen(fromG: 0, toG: 0, list: gs);
        if (all.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Sf.verified_rounded, size: 54, color: brown.withValues(alpha: 0.7)),
                const SizedBox(height: 12),
                Text(tr('لا توجد أخطاء محفوظة'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(tr('الآيات التي تخطئ فيها في التسميع أو الاختبار تظهر هنا لتراجعها.'),
                    textAlign: TextAlign.center, style: TextStyle(height: 1.8, color: softInk(context))),
              ]),
            ),
          );
        }
        if (_kind != 0 && !all.any((m) => m.kinds & _kind != 0)) _kind = 0;
        final list = _kind == 0 ? all : all.where((m) => m.kinds & _kind != 0).toList();
        // the ayahs under their surahs, in the order of the mushaf
        final sorted = [...list]..sort((a, b) => a.g.compareTo(b.g));
        final bySurah = <int, List<Mistake>>{};
        for (final m in sorted) {
          bySurah.putIfAbsent(q.ayahs[m.g].s, () => []).add(m);
        }
        final surahs = {for (final m in all) q.ayahs[m.g].s}.length;

        Widget chip(int k, String name, int n) {
          final on = _kind == k;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _kind = k),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: on ? brown : Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: on ? brown : brown.withValues(alpha: 0.25)),
                ),
                child: Text('$name ${ar(n)}',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: on ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : null)),
              ),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              // the head of «أخطائي»: the same light pane as the head of every page of doing
              child: DarkHead(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${ar(all.length)} ${all.length > 10 ? 'آية' : (all.length > 2 ? 'آيات' : 'آية')} تحتاج مراجعة',
                            style: TextStyle(color: paneInk(context), fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                        Text('في ${ar(surahs)} ${surahs > 10 ? 'سورة' : (surahs > 2 ? 'سور' : 'سورة')}',
                            style: TextStyle(color: paneTone(context), fontSize: 13, fontWeight: FontWeight.w700, height: 1.6)),
                      ]),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: paneInk(context).withValues(alpha: 0.7)),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => GlassDialog(
                            content: Text(tr('مسح كل الأخطاء؟')),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('لا'))),
                              TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('نعم'))),
                            ],
                          ),
                        );
                        if (ok == true) UserStore.I.clearMistakes();
                      },
                      child: Text(tr('مسح الكل')),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: brownOf(context),
                          foregroundColor: ThemeData.estimateBrightnessForColor(brownOf(context)) == Brightness.dark ? Colors.white : const Color(0xFF1F1B14),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => voice(sorted.map((m) => m.g).toList()))),
                        icon: const Icon(Sf.mic_rounded, size: 20),
                        label: FittedBox(
                            fit: BoxFit.scaleDown, child: Text(tr('راجعها بالتسميع'), style: TextStyle(fontWeight: FontWeight.w800))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: paneInk(context),
                          side: BorderSide(color: paneInk(context).withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuizScreen(kind: 3))),
                        icon: const Icon(Sf.fact_check_rounded, size: 20),
                        label: FittedBox(
                            fit: BoxFit.scaleDown, child: Text(tr('أسئلة أخطائي'), style: TextStyle(fontWeight: FontWeight.w800))),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
            SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                children: [
                  chip(0, 'الكل', all.length),
                  for (final k in _kinds)
                    if (all.any((m) => m.kinds & k.$1 != 0)) chip(k.$1, k.$2, all.where((m) => m.kinds & k.$1 != 0).length),
                ],
              ),
            ),
            for (final e in bySurah.entries) ...[
              SectionTitle('سورة ${surahName(e.key)}',
                  trailing: Text('${ar(e.value.length)}', style: TextStyle(color: softInk(context), fontWeight: FontWeight.w700))),
              for (final m in e.value)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(color: brown.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(10)),
                          child: Text('الآية ${ar(q.ayahs[m.g].a)}',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(spacing: 6, runSpacing: 4, children: [
                            for (final k in _kinds)
                              if (m.kinds & k.$1 != 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Color(k.$3).withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(k.$2, style: TextStyle(fontSize: 11.5, color: Color(k.$3), fontWeight: FontWeight.w700)),
                                ),
                          ]),
                        ),
                        Text('${ar(m.count)} ${m.count == 1 ? 'مرة' : (m.count == 2 ? 'مرتان' : (m.count <= 10 ? 'مرات' : 'مرة'))}',
                            style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
                      ]),
                      const SizedBox(height: 8),
                      Text(q.ayahs[m.g].text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: quranFont(), fontSize: 18, height: 1.9)),
                      if (m.missing.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                              'الكلمات: ${m.missing.take(5).join('، ')}${m.missing.length > 5 ? ' +${ar(m.missing.length - 5)}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: softInk(context), height: 1.6)),
                        ),
                      // how near it is to leaving: three right answers in a row, each a filled mark
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(children: [
                          for (var i = 0; i < Mistake.enough; i++)
                            Container(
                              width: 26,
                              height: 5,
                              margin: const EdgeInsetsDirectional.only(end: 5),
                              decoration: BoxDecoration(color: i < m.right ? const Color(0xFF2E9E5B) : softInk(context).withValues(alpha: 0.28), borderRadius: BorderRadius.circular(3)),
                            ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                                m.right == 0 ? tr('تُحذف بعد 3 إجابات صحيحة متتالية') : '${tr('أصبت')} ${ar(m.right)} ${tr('من أصل')} ${ar(Mistake.enough)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: softInk(context), fontWeight: FontWeight.w600)),
                          ),
                        ]),
                      ),
                      // his own voice at it, when it was kept, and the ayah by the reciter to compare with
                      if (MistakeClips.I.has(m.g))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(children: [
                            Expanded(child: ClipBar(m.g)),
                            IconButton(
                                tooltip: tr('استمع للآية'),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => hearAyah(context, m.g),
                                icon: Icon(Sf.volume_up_rounded, size: 21, color: brown)),
                          ]),
                        ),
                      const SizedBox(height: 2),
                      Row(children: [
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: brown, padding: EdgeInsets.zero),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => voice([m.g]))),
                            icon: const Icon(Sf.mic_rounded, size: 18),
                            label: Text(tr('سمّعها'), style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: brown, padding: EdgeInsets.zero),
                            onPressed: () => MushafScreen.open(context, q.ayahs[m.g].page, flashG: m.g),
                            icon: const Icon(Sf.menu_book_rounded, size: 18),
                            label: Text(tr('المصحف'), style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFF2E7D5B), padding: EdgeInsets.zero),
                            onPressed: () => UserStore.I.removeMistake(m.g),
                            icon: const Icon(Sf.check_rounded, size: 18),
                            label: Text(tr('أتقنتها'), style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class VoiceTestScreen extends StatefulWidget {
  final int fromG, toG;
  final List<int>? list;

  /// Shows the two tabs at the head («الصفحة كاملة» and «آية آية»): he came from reciting a passage,
  /// and may go back to the whole page of the mushaf with the same passage.
  final bool pageTabs;
  final String? rangeName;
  const VoiceTestScreen({super.key, required this.fromG, required this.toG, this.list, this.pageTabs = false, this.rangeName});
  @override
  State<VoiceTestScreen> createState() => _VoiceTestScreenState();
}

class _VoiceTestScreenState extends State<VoiceTestScreen> {
  final SpeechToText _stt = SpeechToText();
  late List<int> items;
  int idx = 0;
  bool ready = false;
  bool listening = false;
  bool show = false;
  bool finished = false;
  String heard = '';
  List<bool> matched = [];
  String? err;
  int correct = 0, wrong = 0;

  @override
  void initState() {
    super.initState();
    items = widget.list ?? [for (var g = widget.fromG; g <= widget.toG; g++) g];
    if (items.isEmpty) items = [widget.fromG];
    _reset();
  }

  @override
  void dispose() {
    _stt.cancel();
    super.dispose();
  }

  int get g => items[idx];

  void _reset() {
    heard = '';
    finished = false;
    matched = List.filled(QuranData.I.cleanWords(g).length, false);
  }

  void _compare() {
    final exp = QuranData.I.cleanWords(g);
    final h = normalizeAr(heard).split(' ').where((w) => w.isNotEmpty).toList();
    matched = matchWords(exp, h);
  }

  bool _starting = false;
  Future<void> _listen() async {
    if (listening) {
      await _stt.stop();
      return;
    }
    if (!ready) {
      // a second press while the microphone is being made ready is one asking, not two
      if (_starting) return;
      _starting = true;
      ready = await _stt.ready(
        onError: (e) {
          if (mounted) setState(() => listening = false);
        },
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => listening = false);
            if (heard.isNotEmpty && !finished) _finish();
          }
        },
      );
      _starting = false;
    }
    // the page may have been left while the microphone was being made ready
    if (!mounted) return;
    if (!ready) {
      setState(() => err = 'التعرّف على الصوت غير متاح. تأكد من السماح للتطبيق باستخدام الميكروفون، ومن وجود تطبيق Google في الجوال.');
      return;
    }
    await AudioCtl.I.stop();
    if (!mounted) return;
    setState(() {
      err = null;
      listening = true;
      _reset();
    });
    try {
      await _stt.listen(
        onResult: (r) {
          if (!mounted) return;
          setState(() {
            heard = r.recognizedWords;
            _compare();
          });
          if (r.finalResult) _finish();
        },
        localeId: 'ar_SA',
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 4),
      );
    } catch (_) {
      // a phone with no speech service of its own (some Huawei phones): it is said, not thrown
      if (mounted) {
        setState(() {
          listening = false;
          err = 'التعرّف على الصوت غير متاح. تأكد من السماح للتطبيق باستخدام الميكروفون، ومن وجود تطبيق Google في الجوال.';
        });
      }
    }
  }

  void _finish() {
    if (finished) return;
    _compare();
    final exp = QuranData.I.cleanWords(g);
    final missing = <String>[for (var i = 0; i < exp.length; i++) if (!matched[i]) exp[i]];
    setState(() {
      finished = true;
      if (missing.isEmpty) {
        correct++;
      } else {
        wrong++;
      }
    });
    if (missing.isNotEmpty) UserStore.I.addMistake(g, missing);
  }

  void _go(int d) {
    final n = idx + d;
    if (n < 0 || n >= items.length) return;
    _stt.cancel();
    setState(() {
      idx = n;
      listening = false;
      show = false;
      _reset();
    });
  }

  /// «الصفحة كاملة»: the same passage inside the page of the mushaf, in this page's place.
  void _toPage() {
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => TasmeeScreen(
            page: QuranData.I.ayahs[widget.fromG].page, fromG: widget.fromG, toG: widget.toG, rangeName: widget.rangeName, verseTabs: true)));
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final ay = q.ayahs[g];
    final words = q.cleanWords(g);
    final display = ay.text.split(' ');
    final useDisplay = display.length == words.length;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GlassAppBar(title: Text('التسميع • ${surahName(ay.s)}')),
      body: ListView(
        padding: barPad(context, const EdgeInsets.fromLTRB(16, 6, 16, 16)),
        children: [
          if (widget.pageTabs)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
              child: LensTabs(
                selected: 1,
                onChanged: (i) {
                  if (i == 0) _toPage();
                },
                items: [(null, tr('الصفحة كاملة')), (null, tr('آية آية'))],
              ),
            ),
          Row(
            children: [
              Text('الآية ${ar(ay.a)}  (${ar(idx + 1)} من ${ar(items.length)})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('صحيحة ${ar(correct)} • خطأ ${ar(wrong)}', style: const TextStyle(fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          // how far he is in the passage
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: items.isEmpty ? 0 : (idx + (finished ? 1 : 0)) / items.length,
              minHeight: 4,
              color: brownOf(context),
              backgroundColor: brownOf(context).withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kGold.withValues(alpha: 0.5)),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var i = 0; i < words.length; i++)
                  _word(
                    useDisplay ? display[i] : words[i],
                    ok: i < matched.length && matched[i],
                    missed: finished && i < matched.length && !matched[i],
                    visible: show || finished || (i < matched.length && matched[i]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => setState(() => show = !show),
                icon: Icon(show ? Sf.visibility_off_rounded : Sf.visibility_rounded),
                label: Text(show ? tr('إخفاء الآية') : 'إظهار الآية'),
              ),
              TextButton.icon(
                onPressed: () => AudioCtl.I.playRange(g, g),
                icon: const Icon(Sf.volume_up_rounded),
                label: Text(tr('استمع للآية')),
              ),
            ],
          ),
          if (err != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(err!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
            ),
          if (finished)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (matched.every((e) => e) ? Colors.green : Colors.orange).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                matched.every((e) => e)
                    ? tr('أحسنت! قرأت الآية كاملة صحيحة')
                    : 'الكلمات الحمراء لم تُقرأ أو قُرئت خطأ، وحُفظت في «أخطائي»',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 18),
          Center(
            child: GestureDetector(
              onTap: _listen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: listening ? 96 : 84,
                height: listening ? 96 : 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: listening ? [Colors.red.shade700, Colors.red.shade400] : const [Color(0xFF3C362D), Color(0xFF1C1914)]),
                  boxShadow: [BoxShadow(color: (listening ? Colors.red : kEmerald).withValues(alpha: 0.4), blurRadius: 20)],
                ),
                child: Icon(listening ? Sf.stop_rounded : Sf.mic_rounded, color: Colors.white, size: 40),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(listening ? tr('أسمعك… اقرأ الآية') : 'اضغط على الميكروفون واقرأ الآية من حفظك',
              textAlign: TextAlign.center),
          if (heard.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('سمعت: $heard', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Colors.grey)),
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: idx > 0 ? () => _go(-1) : null,
                  icon: const Icon(Sf.chevron_right_rounded),
                  label: Text(tr('السابقة')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: idx < items.length - 1 ? () => _go(1) : null,
                  icon: const FwdIcon(),
                  label: Text(tr('التالية')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _word(String w, {required bool ok, required bool missed, required bool visible}) {
    final color = ok
        ? const Color(0xFF2E7D32)
        : missed
            ? Colors.red.shade700
            : null;
    if (!visible) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        width: (w.length * 9).clamp(24, 120).toDouble(),
        height: 10,
        decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(6)),
      );
    }
    return Text(w, style: TextStyle(fontFamily: quranFont(), fontSize: 23, height: 2, color: color));
  }
}

/// Hidden words test.
class HideTestScreen extends StatefulWidget {
  final int fromG, toG;
  const HideTestScreen({super.key, required this.fromG, required this.toG});
  @override
  State<HideTestScreen> createState() => _HideTestScreenState();
}

class _HideTestScreenState extends State<HideTestScreen> {
  double level = 0.5;
  final Set<String> revealed = {};

  bool _hidden(int g, int i) {
    if (level >= 1) return true;
    final h = ((g * 7919 + i * 104729) % 100) / 100.0;
    return h < level;
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('اختبار الإخفاء'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Pills<double>(
              values: const [0.25, 0.5, 0.75, 1.0],
              selected: level,
              label: (v) => v == 1.0 ? 'إخفاء الكل' : 'إخفاء ${ar((v * 100).round())}٪',
              onChanged: (v) => setState(() {
                level = v;
                revealed.clear();
              }),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.toG - widget.fromG + 1,
              itemBuilder: (_, k) {
                final g = widget.fromG + k;
                final ay = q.ayahs[g];
                final words = ay.text.split(' ');
                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var i = 0; i < words.length; i++)
                              GestureDetector(
                                onTap: () => setState(() => revealed.add('$g:$i')),
                                child: _hidden(g, i) && !revealed.contains('$g:$i')
                                    ? Container(
                                        margin: const EdgeInsets.symmetric(vertical: 10),
                                        width: (words[i].length * 8).clamp(24, 110).toDouble(),
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: kGold.withValues(alpha: 0.45),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      )
                                    : Text(words[i], style: TextStyle(fontFamily: quranFont(), fontSize: 21, height: 2)),
                              ),
                            Text('${ayahMark(ay.a)}', style: TextStyle(fontFamily: quranFont(), fontSize: 18, color: kGoldDeep, height: 2)),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => setState(() {
                                for (var i = 0; i < words.length; i++) {
                                  revealed.add('$g:$i');
                                }
                              }),
                              child: Text(tr('إظهار')),
                            ),
                            TextButton(
                              onPressed: () {
                                UserStore.I.addMistake(g, []);
                                toast(context, tr('حُفظت في «أخطائي»'));
                              },
                              child: Text(tr('أخطأت فيها'), style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
