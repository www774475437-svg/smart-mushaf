import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/hifz_store.dart';
import '../services/mistake_clips.dart';
import '../services/offline_asr.dart';
import '../services/recite_ear.dart';
import '../services/recite_matcher.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'page_route.dart';
import 'reader.dart';
import 'tasmee.dart';
import 'voice_kit.dart';

const _green = Color(0xFF2E9E5B), _red = Color(0xFFD0483F), _amber = Color(0xFFB07A00), _blue = Color(0xFF1565C0), _teal = Color(0xFF1F8FA6);

/// «ابحث بصوتك»: he recites a few words of any ayah, and the app says where it is, by its own model and with no
/// internet. With [toTasmee] («من أي مكان») the page of reciting opens at that place while he goes on reciting, and
/// the microphone is never closed between the two.
class VoiceFindScreen extends StatefulWidget {
  final bool toTasmee;
  const VoiceFindScreen({super.key, this.toTasmee = false});
  @override
  State<VoiceFindScreen> createState() => _VoiceFindScreenState();
}

class _VoiceFindScreenState extends State<VoiceFindScreen> {
  bool on = false, _starting = false, _handed = false;
  String _done = '', heard = '';
  String? err;
  LocHit? hit;

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
  }

  @override
  void dispose() {
    // handed to the page of reciting: the microphone is its own now
    if (!_handed) OfflineAsr.I.close();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_starting) return;
    if (on) {
      await OfflineAsr.I.pause();
      if (mounted) setState(() => on = false);
      return;
    }
    _starting = true;
    final k = await earModel();
    if (k == null) {
      _starting = false;
      if (mounted) setState(() => err = tr('نموذج التسميع غير موجود في هذا الجهاز.'));
      return;
    }
    await AudioCtl.I.stop();
    await OfflineAsr.I.use(k);
    _done = '';
    final e = await OfflineAsr.I.start(_hear);
    _starting = false;
    if (!mounted) {
      OfflineAsr.I.close();
      return;
    }
    setState(() {
      on = e == null;
      err = e;
      heard = '';
      hit = null;
    });
  }

  void _hear(String t, bool fin, bool faint) {
    if (!mounted || !on || faint || _handed) return;
    final all = '$_done $t'.trim();
    if (fin) _done = all;
    final ws = [for (final w in all.split(' ')) if (normalizeAr(w).isNotEmpty) normalizeAr(w)];
    // a letter or two out of the room's own sound is not his voice: nothing is written for it (as in the search)
    final letters = ws.fold<int>(0, (n, w) => n + w.length);
    if (letters < 3 || (ws.length == 1 && letters < 4 && !fin)) return;
    setState(() => heard = all);
    if (ws.length < 3) return;
    final h = quranLocator().find(ws, minWords: 3, minLetters: 10);
    if (h == null) return;
    HapticFeedback.mediumImpact();
    if (widget.toTasmee) {
      _handed = true;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.ayahs[h.endG].page.clamp(1, 604), found: h)));
      return;
    }
    OfflineAsr.I.pause();
    setState(() {
      on = false;
      hit = h;
    });
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final q = QuranData.I;
    final h = hit;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr(widget.toTasmee ? 'سمّع من أي مكان' : 'ابحث بصوتك'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 30)), children: [
        if (h == null) ...[
          const SizedBox(height: 18),
          Center(child: MicButton(on: on, onTap: _toggle)),
          const SizedBox(height: 6),
          Text(tr(on ? 'أسمعك… اقرأ من أي آية' : (widget.toTasmee ? 'المس الدائرة، واقرأ من أي آية تحفظها' : 'المس الدائرة، واقرأ أي آية')),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.6)),
          const SizedBox(height: 4),
          Text(tr(widget.toTasmee ? 'بعد ثلاث كلمات أو أكثر يعرف التطبيق موضعك، ويفتح صفحته ويتابعك فيها.' : 'تكفي ثلاث كلمات أو أكثر من الآية، فيخبرك التطبيق أين هي.'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.8, color: soft)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Sf.offline_bolt_rounded, size: 18, color: Color(0xFF34C759)),
            const SizedBox(width: 6),
            Text(tr('يسمعك على جوالك، بلا إنترنت'), style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
          ]),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(err!, textAlign: TextAlign.center, style: const TextStyle(color: _red, fontSize: 13.5))),
          if (heard.isNotEmpty && AppSettings.I.tasShowHeard)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(heard.length > 90 ? '…${heard.substring(heard.length - 90)}' : heard, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: soft, height: 1.7)),
            ),
          if (on && heard.split(' ').length >= 8)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(tr('لم يتبيّن الموضع بعد. أكمل القراءة، فبعض الآيات تتشابه أوائلها.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
            ),
        ] else ...[
          SoftCard(
            tint: _teal,
            radius: 26,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const TintSquare(Sf.my_location_rounded, _teal, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('سورة ${surahName(q.ayahs[h.g].s)} • ${tr('الآية')} ${ar(q.ayahs[h.g].a)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.5)),
                    Text('${tr('صفحة')} ${ar(q.ayahs[h.g].page)} • ${tr('الجزء')} ${ar(q.ayahs[h.g].juz)}', style: TextStyle(fontSize: 13, color: soft, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              MushafAyah(h.g, size: 22, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context)),
            ]),
          ),
          const SizedBox(height: 14),
          SoftButton(label: tr('افتح في المصحف'), icon: Sf.menu_book_rounded, onTap: () => MushafScreen.open(context, q.ayahs[h.g].page, flashG: h.g)),
          const SizedBox(height: 10),
          SoftButton(
            soft: true,
            label: tr('سمّع من هنا'),
            icon: Sf.mic_rounded,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => TasmeeScreen(page: q.ayahs[h.g].page, fromG: h.g, toG: q.surahEndG(q.ayahs[h.g].s), rangeName: 'سورة ${surahName(q.ayahs[h.g].s)}', autoStart: true))),
          ),
          const SizedBox(height: 10),
          SoftButton(soft: true, label: tr('ابحث مرة أخرى'), icon: Sf.refresh_rounded, onTap: () => setState(() {
                hit = null;
                heard = '';
              })),
        ],
      ]),
    );
  }
}

/// A test answered by his own voice. «أكمل بصوتك»: the opening of an ayah of what he memorizes is shown, and he goes
/// on with the rest of it and the ayah after it. With [mistakes]: the ayahs he erred in, each hidden whole and
/// recited from memory; a right one is a step toward its leaving «أخطائي», a wrong one begins its count again.
class VoiceQuizScreen extends StatefulWidget {
  final List<int>? mistakes;
  const VoiceQuizScreen({super.key, this.mistakes});
  @override
  State<VoiceQuizScreen> createState() => _VoiceQuizScreenState();
}

class _VoiceQuizScreenState extends State<VoiceQuizScreen> {
  final ReciteEar ear = ReciteEar();
  final _rnd = math.Random();
  late final List<int> items;
  int at = 0, right = 0, _shown = 0;
  bool judged = false, ended = false, _was = false;

  bool get _review => widget.mistakes != null;

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
    items = _review ? [...widget.mistakes!] : _draw(5);
    ear.addListener(_on);
    ear.onDone = _judge;
    if (items.isEmpty) {
      ended = true;
    } else {
      _set();
    }
  }

  @override
  void dispose() {
    ear.removeListener(_on);
    ear.dispose();
    super.dispose();
  }

  void _on() {
    if (mounted) setState(() {});
  }

  /// Ayahs of what he memorizes (of the last juz when he has not said), long enough to be gone on with.
  List<int> _draw(int n) {
    final q = QuranData.I;
    var pool = HifzStore.I.known().toList();
    if (pool.length < 12) pool = [for (var g = q.juzStartG[30]; g < q.ayahs.length; g++) g];
    pool = [for (final g in pool) if (q.cleanWords(g).length >= 5) g]..shuffle(_rnd);
    return pool.take(n).toList();
  }

  int get g => items[at];

  void _set() {
    final q = QuranData.I;
    final n = q.cleanWords(g).length;
    // the next ayah is asked with it when it is of the same surah and what is left of this one is short
    final more = !_review && g < q.surahEndG(q.ayahs[g].s) && n <= 9;
    ear.set(wordsOfAyahs(g, more ? g + 1 : g));
    _shown = _review ? 0 : (n >= 8 ? 3 : 2);
    ear.startAt(_shown);
    judged = false;
  }

  Future<void> _mic() async {
    if (ear.on) {
      await ear.stop();
    } else {
      _was = true;
      await ear.start();
    }
  }

  void _judge() {
    if (judged || !mounted) return;
    ear.stop();
    final ok = ear.wrong == 0;
    final by = <int, List<String>>{};
    for (final w in ear.words) {
      final v = ear.state[w.key];
      if (v == 2 || v == 3) (by[w.g] ??= []).add(w.norm);
    }
    if (_review) {
      UserStore.I.mistakeAnswered(g, ok);
    } else {
      by.forEach((k, l) => UserStore.I.addMistake(k, l, kinds: 1));
    }
    final snd = ear.wrongPcm;
    if (snd != null && by.isNotEmpty) MistakeClips.I.keep(by.keys.first, snd);
    UserStore.I.logQuiz(ok);
    if (ok) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.heavyImpact();
    }
    setState(() {
      judged = true;
      if (ok) right++;
    });
  }

  /// He does not know it: what is left is shown, and counted against him.
  void _giveUp() {
    ear.reveal();
    _judge();
  }

  void _next() {
    if (at + 1 >= items.length) {
      ear.stop();
      setState(() => ended = true);
      return;
    }
    setState(() {
      at++;
      _set();
    });
    // he was answering by voice: the next one is heard at once
    if (_was) ear.start();
  }

  Widget _word(MWord w) {
    final v = ear.state[w.key];
    if (v == null) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
        width: (w.text.length * 7.0).clamp(26.0, 96.0),
        height: 11,
        decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(6)),
      );
    }
    final dark = isDark(context);
    final c = switch (v) {
      1 => dark ? const Color(0xFF6FD39A) : _green,
      2 => dark ? const Color(0xFFFF8A80) : _red,
      3 => dark ? const Color(0xFFFFD970) : _amber,
      4 => dark ? const Color(0xFF82B1FF) : _blue,
      _ => Theme.of(context).colorScheme.onSurface,
    };
    return Text(w.text, style: TextStyle(fontFamily: quranFont(), fontSize: 24, height: 1.9, color: c));
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final soft = softInk(context);
    final title = _review ? 'راجع أخطاءك بصوتك' : 'أكمل بصوتك';
    if (ended) {
      final n = items.length;
      final pct = n == 0 ? 0 : (right * 100 / n).round();
      return Scaffold(
        appBar: GlassAppBar(title: Text(tr(title))),
        body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(18, 30, 18, 30)), children: [
          if (n == 0)
            Text(tr('لا مواضع تُراجع الآن.'), textAlign: TextAlign.center, style: const TextStyle(height: 1.8))
          else ...[
            Center(
              child: ProgressRing(
                value: pct / 100,
                size: 116,
                stroke: 9,
                color: pct >= 80 ? _green : const Color(0xFFE08A1E),
                alive: false,
                child: Text('${ar(pct)}%', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 14),
            Center(child: Text('${tr('أصبت في')} ${ar(right)} ${tr('من أصل')} ${ar(n)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            const SizedBox(height: 6),
            Text(tr(right == n ? 'بارك الله في حفظك.' : 'ما أخطأت فيه حُفظ في «أخطائي» لتراجعه.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.8)),
          ],
          const SizedBox(height: 22),
          if (!_review)
            SoftButton(
                label: tr('اختبار جديد'),
                icon: Sf.refresh_rounded,
                onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const VoiceQuizScreen()))),
          const SizedBox(height: 10),
          SoftButton(soft: true, label: tr('تم'), icon: Sf.check_rounded, onTap: () => Navigator.of(context).maybePop()),
        ]),
      );
    }
    final ay = q.ayahs[g];
    final ok = judged && ear.wrong == 0;
    final left = _review ? (UserStore.I.mistakes.where((m) => m.g == g).map((m) => Mistake.enough - m.right).firstOrNull ?? 0) : 0;
    Widget help(IconData i, String t, VoidCallback f) => Expanded(
          child: TextButton.icon(
            onPressed: judged ? null : f,
            style: TextButton.styleFrom(foregroundColor: brownOf(context), padding: const EdgeInsets.symmetric(horizontal: 4)),
            icon: Icon(i, size: 18),
            label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr(t), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
          ),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr(title))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 24)), children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(30)),
            child: Text('${ar(at + 1)} ${tr('من أصل')} ${ar(items.length)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brownOf(context))),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text('سورة ${surahName(ay.s)}${judged || _review ? ' • ${tr('الآية')} ${ar(ay.a)}' : ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          Text('${tr('صحيح')} ${ar(right)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _green)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: (at + (judged ? 1 : 0)) / items.length, minHeight: 4, color: brownOf(context), backgroundColor: brownOf(context).withValues(alpha: 0.14)),
        ),
        const SizedBox(height: 12),
        SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 7, children: [for (final w in ear.words) _word(w)]),
          ),
        ),
        const SizedBox(height: 6),
        Text(tr(_review ? 'اقرأ الآية كاملة من حفظك' : 'أكمل من حيث انتهى المكتوب'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: soft, height: 1.7)),
        if (ear.err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(ear.err!, textAlign: TextAlign.center, style: const TextStyle(color: _red, fontSize: 13.5))),
        if (!judged) ...[
          const SizedBox(height: 4),
          Center(child: MicButton(on: ear.on, onTap: _mic, size: 84)),
          Text(tr(ear.on ? 'أسمعك…' : 'المس الدائرة واقرأ'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [
            help(Sf.lightbulb_outline_rounded, 'ذكّرني بكلمة', ear.tell),
            help(Sf.visibility_rounded, 'لا أعرف', _giveUp),
            help(Sf.redo_rounded, 'تخطَّ', _next),
          ]),
        ] else ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: (ok ? _green : _red).withValues(alpha: 0.11), borderRadius: BorderRadius.circular(16)),
            child: Text(
                ok
                    ? (_review ? (left <= 0 ? tr('أحسنت، أتقنتها وحُذفت من أخطائك') : '${tr('أحسنت. بقي لتُحذف من أخطائك')}: ${ar(left)}') : tr('أحسنت، بلا خطأ'))
                    : tr(_review ? 'لم تُتقنها بعد، ويبدأ عدّها من جديد' : 'الكلمات الملوّنة تحتاج مراجعة، وحُفظت في «أخطائي»'),
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, height: 1.6, color: ok ? _green : _red)),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextButton.icon(
                  onPressed: () => hearAyah(context, g),
                  style: TextButton.styleFrom(foregroundColor: brownOf(context)),
                  icon: const Icon(Sf.volume_up_rounded, size: 19),
                  label: Text(tr('استمع للآية'), style: const TextStyle(fontWeight: FontWeight.w700))),
            ),
            Expanded(
              child: TextButton.icon(
                  onPressed: () => MushafScreen.open(context, ay.page, flashG: g),
                  style: TextButton.styleFrom(foregroundColor: brownOf(context)),
                  icon: const Icon(Sf.menu_book_rounded, size: 19),
                  label: Text(tr('افتح في المصحف'), style: const TextStyle(fontWeight: FontWeight.w700))),
            ),
          ]),
          ListenableBuilder(
            listenable: MistakeClips.I,
            builder: (context, _) => !ok && MistakeClips.I.has(g) ? Padding(padding: const EdgeInsets.only(bottom: 8), child: ClipBar(g)) : const SizedBox.shrink(),
          ),
          SoftButton(label: tr(at + 1 >= items.length ? 'النتيجة' : 'التالي'), icon: Sf.arrow_back_rounded, onTap: _next),
        ],
      ]),
    );
  }
}
