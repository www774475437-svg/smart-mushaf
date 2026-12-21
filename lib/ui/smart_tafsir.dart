import 'dart:async';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../data/reciters.dart';
import '../services/audio.dart';
import '../services/tts.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'reader.dart';

/// «التفسير الذكي»: browse a page's tafsir, listen to it, search inside tafsir.
class SmartTafsirScreen extends StatefulWidget {
  const SmartTafsirScreen({super.key});
  @override
  State<SmartTafsirScreen> createState() => _SmartTafsirScreenState();
}

class _SmartTafsirScreenState extends State<SmartTafsirScreen> {
  int page = UserStore.I.lastPage;
  String tafsirId = AppSettings.I.tafsirId;
  final _search = TextEditingController();
  List<int>? results;
  bool searching = false;

  @override
  void dispose() {
    Tts.I.stop();
    _search.dispose();
    super.dispose();
  }

  Future<void> _doSearch() async {
    final v = _search.text.trim();
    if (v.isEmpty) {
      setState(() => results = null);
      return;
    }
    setState(() => searching = true);
    var t = TafsirService.I.byId(tafsirId);
    if (!await TafsirService.I.isAvailableOffline(t)) t = TafsirService.I.byId('muyassar');
    final r = await TafsirService.I.search(t, v);
    if (mounted) {
      setState(() {
        results = r;
        searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final ids = q.pageAyahs[page];
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('التفسير الذكي'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.fromLTRB(16, 4, 16, 30)),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF3C362D), Color(0xFF2A251E), Color(0xFF1C1914)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Sf.lightbulb_rounded, color: Colors.white, size: 34),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr('اقرأ تفسير الصفحة كاملة من ثمانية تفاسير، واستمع إليه بصوت مقروء، وابحث عن أي معنى داخل التفاسير.'),
                        style: TextStyle(color: Colors.white, height: 1.7),
                      ),
                    ),
                  ],
                ),
                if (kUnfinishedOn) const SizedBox(height: 10),
                if (kUnfinishedOn) Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                        onPressed: () => showSoon(context),
                        icon: const Icon(Sf.question_answer_rounded),
                        label: Text(tr('اسأل عن الصفحة')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                        onPressed: () => showSoon(context, title: tr('تفسير ابن عثيمين')),
                        icon: const Icon(Sf.menu_book_rounded),
                        label: Text(tr('ابن عثيمين')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _doSearch(),
            decoration: InputDecoration(
              hintText: tr('ابحث عن معنى في التفسير… (مثال: الصبر)'),
              prefixIcon: const Icon(Sf.manage_search_rounded),
              suffixIcon: IconButton(icon: const Icon(Sf.arrow_back_rounded), onPressed: _doSearch),
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
          if (searching) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
          if (results != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Text('${ar(results!.length)} نتيجة', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() {
                      results = null;
                      _search.clear();
                    }),
                    child: Text(tr('إغلاق البحث')),
                  ),
                ],
              ),
            ),
            for (final g in results!.take(100))
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  title: Text(q.ayahs[g].text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: quranFont(), fontSize: 17, height: 1.8)),
                  subtitle: Text(q.ayahs[g].ref),
                  onTap: () => setState(() {
                    page = q.ayahs[g].page;
                    results = null;
                  }),
                ),
              ),
          ],
          if (results == null) ...[
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in kTafsirs)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(t.name),
                        selected: t.id == tafsirId,
                        onSelected: (_) {
                          Tts.I.stop();
                          setState(() => tafsirId = t.id);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: page > 1 ? () => setState(() => page--) : null,
                  icon: const Icon(Sf.chevron_right_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text('صفحة ${ar(page)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text('سورة ${surahName(q.surahOfPage(page))} • الجزء ${ar(q.juzOfPage(page))}',
                          style: const TextStyle(fontSize: 12.5)),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: page < 604 ? () => setState(() => page++) : null,
                  icon: const FwdIcon(),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => MushafScreen.open(context, page),
                  icon: const Icon(Sf.menu_book_rounded),
                  label: Text(tr('افتح الصفحة في المصحف')),
                ),
                // a man reads the tafsir, not the phone's voice: «المختصر الصوتي», ayah then its meaning
                ListenableBuilder(
                  listenable: AudioCtl.I,
                  builder: (context, _) {
                    final a = AudioCtl.I;
                    final on = a.active && a.playingReciter?.id == kMukhtasarId && a.currentG != null && ids.contains(a.currentG);
                    return TextButton.icon(
                      onPressed: () {
                        if (on) {
                          a.stop();
                          return;
                        }
                        if (ids.isEmpty) return;
                        a.playRange(ids.first, ids.last, reciter: Reciters.I.mukhtasar);
                      },
                      icon: Icon(on ? Sf.stop_rounded : Sf.headphones_rounded),
                      label: Text(on ? tr('إيقاف') : tr('استمع: المختصر الصوتي')),
                    );
                  },
                ),
              ],
            ),
            for (final g in ids)
              _AyahTafsir(key: ValueKey('$tafsirId:$g'), g: g, tafsirId: tafsirId, cs: cs),
            const SizedBox(height: 16),
            if (kUnfinishedOn || QuranData.I.asbab.isNotEmpty) Material(
              color: cs.surface,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                leading: const IconSquare(Sf.history_edu_rounded, Color(0xFF6D4C41)),
                title: Text(tr('أسباب النزول'), style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(tr('الصحيح المسند من أسباب النزول — مقبل الوادعي')),
                trailing: const FwdIcon(),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AsbabScreen())),
              ),
            ),
            const SizedBox(height: 12),
            if (kUnfinishedOn) Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: kGold.withValues(alpha: 0.5)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                tr('تفسير ابن عثيمين رَحِمَهُ الله وصوته سيُضافان بإذن الله عند توفر نسخة موثوقة من تفسيره، بنقل كلامه بنصّه مع ذكر المصدر.'),
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.7),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AyahTafsir extends StatefulWidget {
  final int g;
  final String tafsirId;
  final ColorScheme cs;
  const _AyahTafsir({super.key, required this.g, required this.tafsirId, required this.cs});
  @override
  State<_AyahTafsir> createState() => _AyahTafsirState();
}

class _AyahTafsirState extends State<_AyahTafsir> {
  late Future<String> f;
  @override
  void initState() {
    super.initState();
    f = TafsirService.I.get(widget.tafsirId, widget.g);
  }

  @override
  Widget build(BuildContext context) {
    final ay = QuranData.I.ayahs[widget.g];
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: widget.cs.surface, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MushafAyah(ay.g, size: 19, ink: widget.cs.onSurface, dark: isDark(context)),
          const Divider(),
          FutureBuilder<String>(
            future: f,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(10), child: LinearProgressIndicator());
              }
              if (snap.hasError) {
                return Text(tr('هذا التفسير يحتاج إلى الإنترنت، أو حمّله من الإعدادات.'), textAlign: TextAlign.center);
              }
              return SelectableText(snap.data ?? '', style: const TextStyle(fontSize: 15.5, height: 1.85));
            },
          ),
        ],
      ),
    );
  }
}

class AsbabScreen extends StatelessWidget {
  const AsbabScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final keys = q.asbab.keys.toList()..sort();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('أسباب النزول'))),
      body: keys.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  tr('سيُضاف هنا كتاب «الصحيح المسند من أسباب النزول» للشيخ مقبل بن هادي الوادعي رَحِمَهُ الله بنصّه، وتظهر كل رواية تحت آيتها في المصحف.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.8),
                ),
              ),
            )
          : ListView.builder(
              padding: barPad(context, const EdgeInsets.fromLTRB(12, 8, 12, 30)),
              itemCount: keys.length,
              itemBuilder: (_, i) {
                final g = keys[i];
                final ay = q.ayahs[g];
                // the app's white cards, set apart; the ayah in the mushaf's own letters with its colours
                return Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: SoftCard(
                    radius: 24,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(ay.ref, style: const TextStyle(color: kGoldDeep, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        MushafAyah(g, size: 21, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context), align: WrapAlignment.start),
                        const Divider(height: 24),
                        Text(q.asbab[g]!, style: const TextStyle(height: 1.8)),
                        const SizedBox(height: 10),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: SizedBox(
                            width: 170,
                            child: SoftButton(
                              label: tr('افتح في المصحف'),
                              icon: Sf.menu_book_rounded,
                              soft: true,
                              height: 42,
                              onTap: () => MushafScreen.open(context, ay.page, flashG: g),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
