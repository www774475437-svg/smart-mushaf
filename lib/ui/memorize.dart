import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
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
    return DefaultTabController(
      length: 3,
      initialIndex: widget.tab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('الحفظ والتسميع')),
          bottom: TabBar(tabs: [
            Tab(text: tr('التسميع بالصوت')),
            Tab(text: tr('اختبار الإخفاء')),
            Tab(text: tr('أخطائي')),
          ]),
        ),
        body: TabBarView(
          children: [
            _withPicker(n, (fromG, toG) => _StartCard(
                  icon: Icons.mic_rounded,
                  title: tr('سمّع حفظك بصوتك'),
                  text: tr('اقرأ الآيات من حفظك، والتطبيق يُظهر الكلمات الصحيحة بالأخضر، وينبّهك على الكلمات التي أخطأت فيها أو نسيتها، ويحفظها في «أخطائي» لتراجعها.'),
                  button: 'ابدأ التسميع',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => VoiceTestScreen(fromG: fromG, toG: toG))),
                )),
            _withPicker(n, (fromG, toG) => _StartCard(
                  icon: Icons.visibility_off_rounded,
                  title: tr('اختبار الإخفاء'),
                  text: tr('تُخفى كلمات الآيات، فتقرأها من حفظك ثم تضغط على الكلمة لتتأكد. ويمكنك تسجيل الآية التي أخطأت فيها.'),
                  button: 'ابدأ الاختبار',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => HideTestScreen(fromG: fromG, toG: toG))),
                )),
            const _MistakesTab(),
          ],
        ),
      ),
    );
  }

  Widget _withPicker(int n, Widget Function(int fromG, int toG) child) {
    final q = QuranData.I;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([UserStore.I, AppSettings.I]),
          builder: (context, _) {
            final due = AppSettings.I.smartReview ? UserStore.I.dueReviews : const <int>[];
            if (due.isEmpty) return const SizedBox.shrink();
            return GroupCard(title: tr('مراجعة اليوم'), children: [
              for (final d in due.take(6))
                ListTile(
                  leading: const IconSquare(Icons.event_repeat_rounded, Color(0xFF2E7D32)),
                  title: Text('راجع سورة ${surahName(d)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('سمّعها ثم اختر النتيجة')),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.surahPage(d)))),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: tr('بلا أخطاء'),
                        icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32)),
                        onPressed: () => UserStore.I.reviewed(d, true),
                      ),
                      IconButton(
                        tooltip: tr('أخطأت'),
                        icon: const Icon(Icons.cancel_rounded, color: Colors.red),
                        onPressed: () => UserStore.I.reviewed(d, false),
                      ),
                    ],
                  ),
                ),
            ]);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.at(s, from).page))),
            icon: const Icon(Icons.mic_rounded),
            label: Text(tr('سمِّع داخل صفحة المصحف')),
          ),
        ),
        GroupCard(children: [
          ListTile(
            leading: const IconSquare(Icons.menu_book_rounded, kEmerald),
            title: Text(tr('السورة')),
            trailing: DropdownButton<int>(borderRadius: BorderRadius.circular(20), 
              value: s,
              underline: const SizedBox.shrink(),
              items: [for (var i = 1; i <= 114; i++) DropdownMenuItem(value: i, child: Text('${ar(i)}. ${surahName(i)}'))],
              onChanged: (v) => _setSurah(v ?? s),
            ),
          ),
          ListTile(
            leading: const IconSquare(Icons.first_page_rounded, kGoldDeep),
            title: Text(tr('من الآية')),
            trailing: DropdownButton<int>(borderRadius: BorderRadius.circular(20), 
              value: from,
              underline: const SizedBox.shrink(),
              items: [for (var i = 1; i <= n; i++) DropdownMenuItem(value: i, child: Text(ar(i)))],
              onChanged: (v) => setState(() {
                from = v ?? from;
                if (to < from) to = from;
              }),
            ),
          ),
          ListTile(
            leading: const IconSquare(Icons.last_page_rounded, kGoldDeep),
            title: Text(tr('إلى الآية')),
            trailing: DropdownButton<int>(borderRadius: BorderRadius.circular(20), 
              value: to,
              underline: const SizedBox.shrink(),
              items: [for (var i = from; i <= n; i++) DropdownMenuItem(value: i, child: Text(ar(i)))],
              onChanged: (v) => setState(() => to = v ?? to),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        child(q.gOf(s, from), q.gOf(s, to)),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: UserStore.I,
          builder: (context, _) {
            final mem = UserStore.I.memorized.contains(s);
            return GroupCard(children: [
              SwitchListTile(
                secondary: const IconSquare(Icons.verified_rounded, Color(0xFF2E7D32)),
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

class _StartCard extends StatelessWidget {
  final IconData icon;
  final String title, text, button;
  final VoidCallback onTap;
  const _StartCard({required this.icon, required this.title, required this.text, required this.button, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: kEmerald,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: kGold, size: 28),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          Text(text, style: const TextStyle(color: Colors.white70, height: 1.7)),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
                backgroundColor: kGold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
            child: Text(button, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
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
      listenable: UserStore.I,
      builder: (context, _) {
        final all = UserStore.I.mistakes;
        final q = QuranData.I;
        if (all.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.verified_rounded, size: 54, color: brown.withValues(alpha: 0.7)),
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
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0xFF9A6A2C), Color(0xFF6E4A1E), Color(0xFF3F3220)],
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${ar(all.length)} ${all.length > 10 ? 'آية' : (all.length > 2 ? 'آيات' : 'آية')} تحتاج مراجعة',
                            style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                        Text('في ${ar(surahs)} ${surahs > 10 ? 'سورة' : (surahs > 2 ? 'سور' : 'سورة')}',
                            style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 13, height: 1.6)),
                      ]),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.white70),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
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
                          backgroundColor: const Color(0xFFF6E3B8),
                          foregroundColor: const Color(0xFF3F3220),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => VoiceTestScreen(fromG: 0, toG: 0, list: sorted.map((m) => m.g).toList()))),
                        icon: const Icon(Icons.mic_rounded, size: 20),
                        label: FittedBox(
                            fit: BoxFit.scaleDown, child: Text(tr('راجعها بالتسميع'), style: TextStyle(fontWeight: FontWeight.w800))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white38),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuizScreen(kind: 3))),
                        icon: const Icon(Icons.fact_check_rounded, size: 20),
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
                      const SizedBox(height: 2),
                      Row(children: [
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: brown, padding: EdgeInsets.zero),
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => VoiceTestScreen(fromG: 0, toG: 0, list: [m.g]))),
                            icon: const Icon(Icons.mic_rounded, size: 18),
                            label: Text(tr('سمّعها'), style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: brown, padding: EdgeInsets.zero),
                            onPressed: () => MushafScreen.open(context, q.ayahs[m.g].page, flashG: m.g),
                            icon: const Icon(Icons.menu_book_rounded, size: 18),
                            label: Text(tr('المصحف'), style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFF2E7D5B), padding: EdgeInsets.zero),
                            onPressed: () => UserStore.I.removeMistake(m.g),
                            icon: const Icon(Icons.check_rounded, size: 18),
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
  const VoiceTestScreen({super.key, required this.fromG, required this.toG, this.list});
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

  Future<void> _listen() async {
    if (listening) {
      await _stt.stop();
      return;
    }
    if (!ready) {
      ready = await _stt.initialize(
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
    }
    if (!ready) {
      setState(() => err = 'التعرّف على الصوت غير متاح. تأكد من السماح للتطبيق باستخدام الميكروفون، ومن وجود تطبيق Google في الجوال.');
      return;
    }
    await AudioCtl.I.stop();
    setState(() {
      err = null;
      listening = true;
      _reset();
    });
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

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final ay = q.ayahs[g];
    final words = q.cleanWords(g);
    final display = ay.text.split(' ');
    final useDisplay = display.length == words.length;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('التسميع • ${surahName(ay.s)}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text('الآية ${ar(ay.a)}  (${ar(idx + 1)} من ${ar(items.length)})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('صحيحة ${ar(correct)} • خطأ ${ar(wrong)}', style: const TextStyle(fontSize: 13)),
            ],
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
                icon: Icon(show ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                label: Text(show ? tr('إخفاء الآية') : 'إظهار الآية'),
              ),
              TextButton.icon(
                onPressed: () => AudioCtl.I.playRange(g, g),
                icon: const Icon(Icons.volume_up_rounded),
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
                  gradient: LinearGradient(colors: listening ? [Colors.red.shade700, Colors.red.shade400] : [kEmeraldDark, kEmerald]),
                  boxShadow: [BoxShadow(color: (listening ? Colors.red : kEmerald).withValues(alpha: 0.4), blurRadius: 20)],
                ),
                child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 40),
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
                  icon: const Icon(Icons.chevron_right_rounded),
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
      appBar: AppBar(title: Text(tr('اختبار الإخفاء'))),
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
                                toast(context, 'حُفظت في «أخطائي»');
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
