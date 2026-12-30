import 'dart:async';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'page_route.dart';

import '../data/kutub.dart';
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
import 'covers.dart';
import 'kutub.dart';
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
          DarkHead(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Sf.lightbulb_rounded, color: paneTone(context), size: 28),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr('اقرأ تفسير الصفحة كاملة من ثمانية تفاسير، واستمع إليه بصوت مقروء، وابحث عن أي معنى داخل التفاسير.'),
                        style: TextStyle(color: paneInk(context), fontSize: 14, height: 1.7),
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
                            foregroundColor: paneInk(context), side: BorderSide(color: paneInk(context).withValues(alpha: 0.3))),
                        onPressed: () => showSoon(context),
                        icon: const Icon(Sf.question_answer_rounded),
                        label: Text(tr('اسأل عن الصفحة')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: paneInk(context), side: BorderSide(color: paneInk(context).withValues(alpha: 0.3))),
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
            Wrap(
              alignment: WrapAlignment.center,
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

/// «أسباب النزول»: the book's own words at every ayah it speaks of. Its head says what the book is and
/// how much of it is here; under it a search in the words and a choice of one surah; then every place in
/// a card of its own: the ayah in the mushaf's letters, and the book's words with the ayahs it quotes
/// set apart in the Quran's letters.
class AsbabScreen extends StatefulWidget {
  const AsbabScreen({super.key});
  @override
  State<AsbabScreen> createState() => _AsbabScreenState();
}

class _AsbabScreenState extends State<AsbabScreen> {
  String _find = '';
  int _surah = 0; // 0: every surah
  static final _marks = RegExp('[\u064B-\u0652\u0670\u0640]');

  /// The words as they are searched: without their marks, the alefs as one.
  static String _plain(String t) => t.replaceAll(_marks, '').replaceAll(RegExp('[أإآٱ]'), 'ا');

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final all = q.asbab.keys.toList()..sort();
    final brown = brownOf(context);
    final soft = softInk(context);
    if (all.isEmpty) {
      return Scaffold(
        appBar: GlassAppBar(title: Text(tr('أسباب النزول'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Text(
                  tr('سيُضاف هنا كتاب «الصحيح المسند من أسباب النزول» للشيخ مقبل بن هادي الوادعي رَحِمَهُ الله بنصّه، وتظهر كل رواية تحت آيتها في المصحف.'),
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.8),
            ),
          ),
        ),
      );
    }
    final surahs = <int>{for (final g in all) q.ayahs[g].s}.toList()..sort();
    final want = _plain(_find.trim());
    final keys = [
      for (final g in all)
        if ((_surah == 0 || q.ayahs[g].s == _surah) && (want.isEmpty || _plain(q.asbab[g]!).contains(want) || _plain(q.ayahs[g].text).contains(want))) g
    ];
    final ink = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('أسباب النزول'))),
      body: ListView.builder(
        padding: barPad(context, const EdgeInsets.fromLTRB(12, 8, 12, 30)),
        itemCount: keys.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: SoftCard(
                tint: brown,
                radius: 24,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // the book itself at the head: its cover as it stands in the library, its name and author,
                  // and a plain way in to read it from the book
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KitabScreen(id: kAsbabBook))),
                      child: ClassicCover(title: kAsbabTitle, author: 'مقبل الوادعي', color: clothOf(kAsbabBook), width: 74),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('الصحيح المسند من أسباب النزول'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
                        Text(tr('للشيخ مقبل بن هادي الوادعي رَحِمَهُ الله'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          SmallTag('${ar(all.length)} ${tr('موضعًا')}'),
                          SmallTag('${ar(surahs.length)} ${tr('سورة')}'),
                        ]),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  SoftButton(
                    label: tr('اقرأ من الكتاب'),
                    icon: Sf.menu_book_rounded,
                    height: 48,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KitabScreen(id: kAsbabBook))),
                  ),
                ]),
              ),
            );
          }
          if (i == 1) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Row(children: [
                Expanded(child: GlassSearch(hint: tr('ابحث في أسباب النزول'), padding: EdgeInsets.zero, onChanged: (v) => setState(() => _find = v))),
                const SizedBox(width: 8),
                SizedBox(
                  height: 50,
                  child: Glass(
                    radius: 18,
                    child: Center(
                      child: GlassPick<int>(
                        value: _surah,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: ink),
                        items: [(0, tr('كل السور')), for (final n in surahs) (n, surahName(n))],
                        onChanged: (v) => setState(() => _surah = v),
                      ),
                    ),
                  ),
                ),
              ]),
            );
          }
          if (keys.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: AsbabCard(g: keys[i - 2], at: '${ar(i - 1)} / ${ar(keys.length)}', onOpen: (g) => MushafScreen.open(context, q.ayahs[g].page, flashG: g)),
          );
        },
      ),
    );
  }
}

/// A word or a number in the app's colour, on a soft pane of it.
class SmallTag extends StatelessWidget {
  final String text;
  const SmallTag(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(color: brown.withValues(alpha: isDark(context) ? 0.2 : 0.11), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
    );
  }
}

/// One place of «أسباب النزول»: the ayah in the mushaf's letters, and under it the book's own words with the
/// ayahs it quotes set apart in the app's colour. The same card in the page of the book and in the surah's sheet.
class AsbabCard extends StatefulWidget {
  final int g;

  /// Its place among the others, in small letters at the card's end («3 / 78»).
  final String? at;

  /// A long narration shows its beginning only, and the rest at a press: for the sheet, where several stand together.
  final bool short;

  /// Goes to the ayah in the mushaf.
  final ValueChanged<int> onOpen;
  const AsbabCard({super.key, required this.g, required this.onOpen, this.at, this.short = false});
  @override
  State<AsbabCard> createState() => _AsbabCardState();
}

class _AsbabCardState extends State<AsbabCard> {
  bool _all = false;
  static final _quote = RegExp('\uFD3F[^\uFD3E]*\uFD3E');
  static final _hindi = RegExp('[\u0660-\u0669]');

  /// The numbers of the book written as everywhere in the app.
  static String _digits(String t) => t.replaceAllMapped(_hindi, (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30));

  /// How much of a long narration stands before the press.
  static const _head = 330;

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final g = widget.g;
    final ay = q.ayahs[g];
    final soft = softInk(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    final body = TextStyle(fontSize: 15.5, height: 1.9, color: ink);
    // the ayahs the book quotes inside its words: the book's own spelling, set apart by the app's colour
    final ayah = TextStyle(color: brownOf(context), fontWeight: FontWeight.w700);
    var ps = [for (final t in _digits(q.asbab[g]!).split('\n')) if (t.trim().isNotEmpty) t.trim()];
    // the book opens every place with «قوله تعالى:» and the ayah written out: the ayah stands above
    // in the mushaf's own letters, so of that opening only what follows the ayah is kept (which ayahs)
    String? which;
    if (ps.length > 2 && ps[0].length < 24 && ps[1].startsWith('\uFD3F')) {
      final end = ps[1].lastIndexOf('\uFD3E');
      final rest = end < 0 ? '' : ps[1].substring(end + 1).trim();
      which = rest.isEmpty ? null : rest;
      ps = ps.sublist(2);
    }
    final long = ps.fold<int>(0, (n, t) => n + t.length) > _head * 1.5;
    final cut = widget.short && long && !_all;
    var shown = ps;
    if (cut) {
      shown = [];
      var n = 0;
      for (final t in ps) {
        shown.add(t);
        n += t.length;
        if (n >= _head) break;
      }
    }

    // one paragraph of the book: the ayahs it quotes stand out in the app's colour
    Widget para(String t, {bool lead = false, int? lines}) {
      final spans = <InlineSpan>[];
      var at = 0;
      for (final m in _quote.allMatches(t)) {
        if (m.start > at) spans.add(TextSpan(text: t.substring(at, m.start)));
        spans.add(TextSpan(text: t.substring(m.start, m.end), style: ayah));
        at = m.end;
      }
      if (at < t.length) spans.add(TextSpan(text: t.substring(at)));
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(
          TextSpan(style: lead ? body.copyWith(color: soft, fontWeight: FontWeight.w700, fontSize: 13.5) : body, children: spans),
          maxLines: lines,
          overflow: lines == null ? null : TextOverflow.ellipsis,
        ),
      );
    }

    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SmallTag(ay.ref),
          const Spacer(),
          if (widget.at != null) Text(widget.at!, style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 10),
        MushafAyah(g, size: 21, ink: ink, dark: isDark(context), align: WrapAlignment.start),
        const Divider(height: 24),
        if (which != null) para(which, lead: true),
        for (var k = 0; k < shown.length; k++)
          para(shown[k], lead: k == 0 && shown[k].length < 24, lines: cut && k == shown.length - 1 ? 6 : null),
        if (widget.short && long)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), foregroundColor: brownOf(context)),
              onPressed: () => setState(() => _all = !_all),
              child: Text(tr(_all ? 'إخفاء الباقي' : 'اقرأ الباقي'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
            ),
          ),
        const SizedBox(height: 4),
        Row(children: [
          IconButton(
            tooltip: tr('نسخ'),
            icon: Icon(Sf.copy_rounded, size: 20, color: soft),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '${q.asbab[g]!}\n\n${tr('الصحيح المسند من أسباب النزول')} • ${ay.ref}'));
              toast(context, tr('نُسخ'));
            },
          ),
          const Spacer(),
          SizedBox(
            width: 170,
            child: SoftButton(
              label: tr('افتح في المصحف'),
              icon: Sf.menu_book_rounded,
              soft: true,
              height: 42,
              onTap: () => widget.onOpen(g),
            ),
          ),
        ]),
      ]),
    );
  }
}
