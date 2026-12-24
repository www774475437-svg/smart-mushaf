import 'dart:async';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;

import '../demo.dart';
import '../services/settings.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/ask.dart';
import 'ask.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'page_route.dart';
import 'reader.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _c = TextEditingController();
  Timer? _deb;
  int mode = 0; // 0 quran, 1 tafsir
  List<int> results = [];
  List<int> surahs = [];
  bool busy = false;
  final SpeechToText _stt = SpeechToText();
  bool _sttReady = false, listening = false;

  Future<void> _voice() async {
    if (listening) {
      await _stt.stop();
      return;
    }
    if (!_sttReady) {
      try {
        _sttReady = await _stt.initialize(
          onError: (e) {
            if (mounted) setState(() => listening = false);
          },
          onStatus: (s) {
            if ((s == 'done' || s == 'notListening') && mounted) setState(() => listening = false);
          },
        );
      } catch (_) {}
    }
    if (!mounted) return;
    if (!_sttReady) {
      toast(context, tr('البحث بالصوت غير متاح هنا. جرّبه في تطبيق الأندرويد واسمح بالميكروفون.'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      listening = true;
      mode = 0;
    });
    try {
      await _stt.listen(
        onResult: (r) {
          if (!mounted) return;
          _c.text = r.recognizedWords;
          _run();
        },
        localeId: 'ar_SA',
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (_) {
      if (mounted) setState(() => listening = false);
    }
  }

  @override
  void dispose() {
    _deb?.cancel();
    _stt.cancel();
    _c.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 300), _run);
  }

  Future<void> _run() async {
    final v = _c.text.trim();
    if (v.isEmpty) {
      setState(() {
        results = [];
        surahs = [];
      });
      return;
    }
    setState(() => busy = true);
    final n = normalizeAr(v);
    final ss = [for (var s = 1; s <= 114; s++) if (normalizeAr(surahName(s)).contains(n)) s];
    List<int> r;
    if (mode == 0) {
      r = QuranData.I.search(v);
      if (r.isEmpty) r = QuranData.I.looseSearch(v);
    } else {
      r = await TafsirService.I.search(TafsirService.I.byId('muyassar'), v);
    }
    if (!mounted) return;
    setState(() {
      results = r;
      surahs = ss;
      busy = false;
    });
  }

  void _try(String v) {
    _c.text = v;
    _c.selection = TextSelection.collapsed(offset: v.length);
    _run();
  }

  Widget _head(String t, [String? n]) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 6),
        child: Row(children: [
          Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: softInk(context))),
          const Spacer(),
          if (n != null) Text(n, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: softInk(context))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final brown = brownOf(context);
    final soft = softInk(context);
    final v = _c.text.trim();
    // an ayah named outright, such as «البقرة 255» or «آية الكرسي»
    final named = v.length < 3 ? null : AskStore.I.ayahIn(v);
    // a letter alone names nearly every surah: the surahs wait for more of the name
    final ss = normalizeAr(v).length < 2 ? const <int>[] : surahs;
    final rows = <Widget Function()>[
      if (v.isEmpty)
        () => Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('ابحث بكلمة، أو بجزء من آية، أو باسم سورة ورقم آية'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.7)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in const ['الصبر', 'آية الكرسي', 'البقرة 255', 'الكهف'])
                      Pulse(
                        low: 0.95,
                        child: Material(
                          color: brown.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _try(e),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              child: Text(e, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: brown)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ]),
              ),
            ),
      if (v.length >= 2 && !listening && !AskStore.I.hide)
        // the assistant: the same words put to it as a question
        () => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SoftCard(
                radius: 22,
                tint: kAskTone,
                padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 10, 11),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AskScreen(first: v))),
                child: Row(children: [
                  const AskMark(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(tr('اسأل تبيان'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.4)),
                        const SizedBox(width: 8),
                        const AskTrialChip(),
                      ]),
                      Text('«$v»', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                    ]),
                  ),
                  const FwdIcon(size: 20),
                ]),
              ),
            ),
      if (named != null)
        () => Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: SoftCard(
                radius: 22,
                padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 10, 11),
                onTap: () => MushafScreen.open(context, q.ayahs[named].page, flashG: named),
                child: Row(children: [
                  TintSquare(Sf.menu_book_rounded, brown, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('اذهب إلى الآية'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.4)),
                      Text('${q.ayahs[named].ref} • ${tr('صفحة')} ${ar(q.ayahs[named].page)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                    ]),
                  ),
                  const FwdIcon(size: 20),
                ]),
              ),
            ),
      if (ss.isNotEmpty) () => _head(tr('السور')),
      if (ss.isNotEmpty)
        () => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GroupCard(children: [
                for (final s in ss.take(6))
                  InkWell(
                    onTap: () => MushafScreen.open(context, q.surahPage(s)),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
                      child: Row(children: [
                        SurahNumberBadge(s),
                        const SizedBox(width: 12),
                        Expanded(child: Text('سورة ${surahName(s)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                        Text('${tr('صفحة')} ${ar(q.surahPage(s))}', style: TextStyle(fontSize: 12.5, color: soft)),
                        const SizedBox(width: 4),
                        FwdIcon(size: 18, color: soft),
                      ]),
                    ),
                  ),
              ]),
            ),
      if (v.isNotEmpty && !busy) () => _head(tr(mode == 0 ? 'الآيات' : 'في التفسير الميسر'), '${ar(results.length)}${results.length >= 300 ? '+' : ''} ${tr('نتيجة')}'),
      if (v.isNotEmpty && !busy && results.isEmpty)
        () => Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
              child: Text(tr(AskStore.I.hide ? 'لا نتائج بهذه الكلمات. جرّب كلمة أقصر.' : 'لا نتائج بهذه الكلمات. جرّب كلمة أقصر، أو اسأل تبيان.'), style: TextStyle(fontSize: 13.5, height: 1.8, color: soft)),
            ),
    ];
    final top = rows.length;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('البحث'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: TextField(
              controller: _c,
              autofocus: !Demo.on,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: tr(mode == 0 ? 'اكتب كلمة أو جزءًا من آية…' : 'ابحث في التفسير الميسر…'),
                prefixIcon: const Icon(Sf.search_rounded),
                suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (v.isNotEmpty)
                    IconButton(tooltip: tr('مسح'), onPressed: () => _try(''), icon: Icon(Sf.cancel_rounded, size: 20, color: soft)),
                  IconButton(
                    tooltip: tr('البحث بالصوت'),
                    onPressed: _voice,
                    icon: Icon(listening ? Sf.stop_circle_rounded : Sf.mic_rounded, color: listening ? const Color(0xFFC0503E) : brown),
                  ),
                ]),
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Pills<int>(
                values: const [0, 1],
                selected: mode,
                label: (m) => m == 0 ? 'في القرآن' : 'في التفسير',
                onChanged: (m) {
                  setState(() => mode = m);
                  _run();
                },
              ),
            ),
          ),
          if (listening)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(tr('أستمع إليك… اقرأ جزءًا من الآية'), style: const TextStyle(color: Color(0xFFC0503E), fontWeight: FontWeight.w600)),
            ),
          if (busy) const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 0), child: LinearProgressIndicator(minHeight: 2)),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.only(bottom: barRoom(context) + 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: top + (busy ? 0 : results.length),
              itemBuilder: (context, i) {
                if (i < top) return rows[i]();
                final g = results[i - top];
                final a = q.ayahs[g];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SoftCard(
                    radius: 20,
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
                    onTap: () => MushafScreen.open(context, a.page, flashG: g),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(a.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: quranFont(), fontSize: 18.5, height: 1.9)),
                      const SizedBox(height: 4),
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(color: brown.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                          child: Text(a.ref, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown, height: 1.5)),
                        ),
                        const SizedBox(width: 8),
                        Text('${tr('صفحة')} ${ar(a.page)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: soft)),
                      ]),
                    ]),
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
