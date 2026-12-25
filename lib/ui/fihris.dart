import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'ayah_sheet.dart' show kFasilColors, kFasilNames;
import 'books.dart';
import '../data/layout.dart';
import 'covers.dart';
import 'common.dart';

/// The index opened from the three lines of the mushaf: surahs, parts, notes and marks,
/// each on its own tab. [onGo] moves the open mushaf to a page (and lights an ayah).
Future<void> showFihris(BuildContext context, {required int page, required void Function(int page, int? g) onGo}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black26,
    builder: (_) => _Fihris(page: page, onGo: onGo),
  );
}

class _Fihris extends StatefulWidget {
  final int page;
  final void Function(int page, int? g) onGo;
  const _Fihris({required this.page, required this.onGo});
  @override
  State<_Fihris> createState() => _FihrisState();
}

class _Ref {
  final int kind; // 0 page mark, 1 ayah mark, 2 coloured divider, 3 highlight
  final int page, time;
  final int? g;
  final Color color;
  final String title, sub;
  final VoidCallback remove;
  _Ref(this.kind, this.page, this.time, this.g, this.color, this.title, this.sub, this.remove);
}

class _FihrisState extends State<_Fihris> {
  static List<int>? _quarters; // first ayah of each of the 240 quarters
  int tab = 0;
  String filter = '';
  bool byPage = false;
  bool notesByPage = true;
  int kind = -1;
  bool editing = false;

  bool get night => AppSettings.I.theme == ReadTheme.night;
  Color get brown => night ? const Color(0xFFD2B27A) : const Color(0xFF8A5E24);
  Color get ink => night ? const Color(0xFFE9E3D2) : const Color(0xFF1C1810);
  Color get dim => night ? const Color(0xFF9C9684) : const Color(0xFF8C8577);
  Color get card => night ? const Color(0xFF161618) : Colors.white;
  Color get sel => night ? const Color(0xFF28282A) : const Color(0xFFF1ECE2);

  List<int> get quarters {
    if (_quarters != null) return _quarters!;
    final out = List<int>.filled(241, -1);
    for (final a in QuranData.I.ayahs) {
      if (a.hq >= 1 && a.hq <= 240 && out[a.hq] == -1) out[a.hq] = a.g;
    }
    return _quarters = out;
  }

  void _go(int page, [int? g]) {
    Navigator.of(context).pop();
    widget.onGo(page, g);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // the sheet stops at the one line of every sheet, under the clock and the island
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            color: (night ? const Color(0xFF08080A) : const Color(0xFFF2F2F7)).withValues(alpha: 0.95),
            child: ListenableBuilder(
              listenable: Listenable.merge([UserStore.I, AppSettings.I]),
              builder: (context, _) => Column(children: [
                _head(),
                _bookCard(),
                _tabs(),
                Expanded(
                  child: switch (tab) {
                    0 => _surahs(),
                    1 => _parts(),
                    2 => _notes(),
                    _ => _refs(),
                  },
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _head() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Stack(alignment: Alignment.center, children: [
          Text(tr('الفهرس'), style: TextStyle(color: brown, fontSize: 19, fontWeight: FontWeight.w800)),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircle(Sf.close_rounded, size: 44, onTap: () => Navigator.of(context).pop()),
          ),
        ]),
      );

  Widget _bookCard() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        child: Material(
          color: card,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => showBookPicker(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(children: [
                // the mushaf he reads in, as it looks
                if (AppSettings.I.books.isEmpty) MushafCover(size: 34, riwaya: MushafLayout.I.riwayaOn ? MushafLayout.I.rwId : 'hafs') else Icon(Sf.menu_book_rounded, color: brown, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(bookLabel(AppSettings.I.books),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700)),
                    if (AppSettings.I.books.isEmpty && mushafRiwayaName() != null)
                      Text(mushafRiwayaName()!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: ink.withValues(alpha: 0.62), fontSize: 12, fontWeight: FontWeight.w600, height: 1.3)),
                  ]),
                ),
                Text(tr('تغيير'), style: TextStyle(color: brown, fontWeight: FontWeight.w700, fontSize: 14.5)),
              ]),
            ),
          ),
        ),
      );

  Widget _tabs() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
        child: LensTabs(
          dark: night,
          tone: brown,
          selected: tab,
          onChanged: (i) => setState(() => tab = i),
          items: [
            (Sf.format_list_bulleted_rounded, tr('السور')),
            (Sf.grid_view_rounded, tr('الأجزاء')),
            (Sf.edit_note_rounded, tr('الملاحظات')),
            (Sf.bookmark_rounded, tr('العلامات')),
          ],
        ),
      );

  Widget _group(List<Widget> rows) => Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: night ? Colors.white10 : Colors.black12),
            rows[i],
          ]
        ]),
      );

  Widget _pageNo(int p, bool here) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: here ? brown : Colors.transparent, shape: BoxShape.circle),
        child: Text(ar(p),
            style: TextStyle(
                color: here ? (night ? Colors.black : Colors.white) : ink, fontWeight: FontWeight.w700, fontSize: 15)),
      );

  Widget _juzHead(int j) => InkWell(
        onTap: () => _go(QuranData.I.juzPage(j)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 12, 26, 8),
          child: Row(children: [
            Text('الجزء ${ar(j)}', style: TextStyle(color: brown, fontSize: 16, fontWeight: FontWeight.w800)),
            const Spacer(),
            FwdIcon(color: brown, size: 22),
          ]),
        ),
      );

  // ---------- surahs ----------
  Widget _surahRow(int s) {
    final q = QuranData.I;
    final here = q.surahOfPage(widget.page) == s;
    return InkWell(
      onTap: () => _go(q.surahPage(s), q.surahStart[s]),
      child: Container(
        color: here ? sel : null,
        padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(surahName(s), style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('رقمها ${ar(s)}  •  آياتها ${ar(q.surahCount[s])}  •  ${q.surahMeccan[s] ? 'مكيّة' : 'مدنيّة'}',
                  style: TextStyle(color: dim, fontSize: 13)),
            ]),
          ),
          _pageNo(q.surahPage(s), here),
        ]),
      ),
    );
  }

  Widget _surahs() {
    final q = QuranData.I;
    final f = normalizeAr(filter);
    // the search box keeps its place while the list runs under it
    final search = Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: TextField(
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: tr('بحث في أسماء السور'),
            prefixIcon: Icon(Sf.search_rounded, color: dim),
            filled: true,
            fillColor: card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: (v) => setState(() => filter = v.trim()),
        ),
      );
    final items = <Widget>[];
    if (f.isNotEmpty) {
      final found = [
        for (var s = 1; s <= 114; s++)
          if (normalizeAr(surahName(s)).contains(f) || '$s' == filter) s
      ];
      items.add(const SizedBox(height: 8));
      items.add(found.isEmpty ? _empty(Sf.search_off_rounded, 'لا توجد سورة بهذا الاسم', '') : _group([for (final s in found) _surahRow(s)]));
    } else {
      for (var j = 1; j <= 30; j++) {
        final inJuz = [
          for (var s = 1; s <= 114; s++)
            if (q.ayahs[q.surahStart[s]].juz == j) s
        ];
        items.add(_juzHead(j));
        if (inJuz.isNotEmpty) items.add(_group([for (final s in inJuz) _surahRow(s)]));
      }
    }
    return Column(children: [search, Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 30), children: items))]);
  }

  // ---------- parts ----------
  Widget _parts() {
    final q = QuranData.I;
    final qs = quarters;
    final nowHq = q.pageAyahs[widget.page].isEmpty ? 1 : q.ayahs[q.pageAyahs[widget.page].last].hq;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 30, top: 4),
      itemCount: 30,
      itemBuilder: (_, i) {
        final j = i + 1;
        final rows = <Widget>[];
        for (var hq = (j - 1) * 8 + 1; hq <= j * 8; hq++) {
          final g = qs[hq];
          if (g < 0) continue;
          final a = q.ayahs[g];
          final k = (hq - 1) % 4;
          final here = hq == nowHq;
          rows.add(InkWell(
            onTap: () => _go(a.page, g),
            child: Container(
              color: here ? sel : null,
              padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
              child: Row(children: [
                SizedBox(
                  width: 42,
                  height: 42,
                  child: Stack(alignment: Alignment.center, children: [
                    Positioned.fill(
                      child: CircularProgressIndicator(
                        value: k == 0 ? 1 : k / 4,
                        strokeWidth: 2.4,
                        color: brown,
                        backgroundColor: night ? Colors.white12 : const Color(0xFFE6E1D6),
                      ),
                    ),
                    Text(k == 0 ? ar((hq - 1) ~/ 4 + 1) : const ['', '1/4', '1/2', '3/4'][k],
                        style: TextStyle(color: ink, fontSize: k == 0 ? 14 : 12, fontWeight: FontWeight.w800)),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(q.clean[g], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 15.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${k == 0 ? 'الحزب ${ar((hq - 1) ~/ 4 + 1)}  •  ' : ''}${surahName(a.s)}: ${ar(a.a)}',
                        style: TextStyle(color: dim, fontSize: 12.5)),
                  ]),
                ),
                _pageNo(a.page, here),
              ]),
            ),
          ));
        }
        return Column(children: [_juzHead(j), _group(rows)]);
      },
    );
  }

  // ---------- notes ----------
  Widget _seg(bool second, String a, String b, ValueChanged<bool> on) => Container(
        height: 40,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: night ? Colors.white10 : const Color(0xFFE4E1DA), borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          for (final v in [false, true])
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => on(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: second == v ? card : Colors.transparent, borderRadius: BorderRadius.circular(17)),
                  child: Text(v ? b : a, style: TextStyle(color: ink, fontSize: 13.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
        ]),
      );

  Widget _empty(IconData icon, String title, String sub) => Container(
        margin: const EdgeInsets.fromLTRB(14, 40, 14, 0),
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(color: sel, shape: BoxShape.circle),
            child: Icon(icon, color: brown.withValues(alpha: 0.75), size: 34),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800)),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(sub, textAlign: TextAlign.center, style: TextStyle(color: dim, fontSize: 13.5, height: 1.6)),
          ],
        ]),
      );

  Widget _notes() {
    final q = QuranData.I;
    final keys = UserStore.I.notes.keys.toList();
    if (keys.isEmpty) {
      return ListView(children: [_empty(Sf.sticky_note_2_outlined, 'لا توجد ملاحظات', 'اضغط مطولًا على أي آية ثم اختر «ملاحظاتي» لتكتب ملاحظة')]);
    }
    keys.sort();
    if (!notesByPage) keys.sort((a, b) => b.compareTo(a));
    return ListView(padding: const EdgeInsets.only(bottom: 30), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: _seg(!notesByPage, 'من أول المصحف', 'من آخر المصحف', (v) => setState(() => notesByPage = !v)),
      ),
      _group([
        for (final g in keys)
          InkWell(
            onTap: () => _go(q.ayahs[g].page, g),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: Row(children: [
                Icon(Sf.edit_note_rounded, color: brown, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${surahName(q.ayahs[g].s)} — الآية ${ar(q.ayahs[g].a)}',
                        style: TextStyle(color: ink, fontSize: 15.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(UserStore.I.notes[g]!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: dim, fontSize: 13.5, height: 1.5)),
                  ]),
                ),
                _pageNo(q.ayahs[g].page, q.ayahs[g].page == widget.page),
              ]),
            ),
          ),
      ]),
    ]);
  }

  // ---------- marks ----------
  String _ago(int t) {
    if (t <= 0) return '';
    final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(t));
    if (d.inMinutes < 2) return 'الآن';
    if (d.inHours < 1) return 'قبل ${ar(d.inMinutes)} دقيقة';
    if (d.inDays < 1) return 'قبل ${ar(d.inHours)} ساعة';
    if (d.inDays < 30) return 'قبل ${ar(d.inDays)} يومًا';
    if (d.inDays < 365) return 'قبل ${ar(d.inDays ~/ 30)} شهرًا';
    return 'قبل ${ar(d.inDays ~/ 365)} سنة';
  }

  Widget _refs() {
    final q = QuranData.I;
    final u = UserStore.I;
    final all = <_Ref>[];
    for (var i = 0; i < 4; i++) {
      final f = u.fawasil[i];
      if (f == null) continue;
      final a = q.ayahs[f[0]];
      all.add(_Ref(2, a.page, f.length > 1 ? f[1] : 0, f[0], kFasilColors[i], 'الفاصل ${kFasilNames[i]} — ${surahName(a.s)}: ${ar(a.a)}',
          q.clean[f[0]], () => u.setFasil(i, null)));
    }
    for (final b in List.of(u.bookmarks)) {
      if (b.g >= 0) {
        final a = q.ayahs[b.g];
        all.add(_Ref(1, b.page, b.time, b.g, kGold, '${surahName(a.s)} — الآية ${ar(a.a)}', q.clean[b.g], () => u.removeBookmark(b)));
      } else {
        all.add(_Ref(0, b.page, b.time, null, const Color(0xFF8A4B14), 'الصفحة ${ar(b.page)}',
            'سورة ${surahName(q.surahOfPage(b.page))}  •  الجزء ${ar(q.juzOfPage(b.page))}', () => u.removeBookmark(b)));
      }
    }
    for (final e in u.highlights.entries) {
      final a = q.ayahs[e.key];
      all.add(_Ref(3, a.page, 0, e.key, kHighlightColors[e.value.clamp(0, kHighlightColors.length - 1)],
          '${surahName(a.s)} — الآية ${ar(a.a)}', q.clean[e.key], () => u.setHighlight(e.key, null)));
    }
    if (all.isEmpty) {
      return ListView(children: [_empty(Sf.bookmark_border_rounded, 'لا توجد علامات', 'علامة الصفحة من الزر الذي في أعلى المصحف، وعلامة الآية وفواصلها وتظليلها بالضغط المطوّل على الآية')]);
    }
    final shown = [for (final r in all) if (kind < 0 || r.kind == kind) r];
    if (byPage) {
      shown.sort((a, b) => a.page != b.page ? a.page.compareTo(b.page) : (a.g ?? 0).compareTo(b.g ?? 0));
    } else {
      shown.sort((a, b) => b.time != a.time ? b.time.compareTo(a.time) : a.page.compareTo(b.page));
    }
    const kinds = ['علامات الصفحات', 'علامات الآيات', 'الفواصل', 'المظلّلة'];
    Widget chip(int k, String t) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: GestureDetector(
            onTap: () => setState(() => kind = k),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: kind == k ? brown : card, borderRadius: BorderRadius.circular(20)),
              child: Text(t,
                  style: TextStyle(
                      color: kind == k ? (night ? Colors.black : Colors.white) : ink, fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.only(bottom: 30), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: Row(children: [
          Expanded(child: _seg(byPage, 'الأحدث أولًا', 'بترتيب الصفحات', (v) => setState(() => byPage = v))),
          TextButton(
            onPressed: () => setState(() => editing = !editing),
            child: Text(editing ? tr('تم') : 'تعديل', style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ]),
      ),
      SizedBox(
        height: 38,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: [
            chip(-1, 'الكل'),
            for (var k = 0; k < 4; k++)
              if (all.any((r) => r.kind == k)) chip(k, kinds[k]),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (shown.isNotEmpty)
        _group([
          for (final r in shown)
            InkWell(
              onTap: () => _go(r.page, r.g),
              child: Container(
                color: r.page == widget.page ? sel : null,
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                child: Row(children: [
                  Icon(r.kind == 3 ? Sf.circle : Sf.bookmark_rounded, color: r.color, size: r.kind == 3 ? 18 : 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.title, style: TextStyle(color: ink, fontSize: 15.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(r.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink.withValues(alpha: 0.8), fontSize: 14, height: 1.5)),
                      if (_ago(r.time).isNotEmpty) Text(_ago(r.time), style: TextStyle(color: dim, fontSize: 12)),
                    ]),
                  ),
                  if (editing)
                    IconButton(
                      tooltip: tr('حذف'),
                      icon: const Icon(Sf.delete_outline_rounded, color: Color(0xFFB3352E)),
                      onPressed: r.remove,
                    )
                  else
                    _pageNo(r.page, r.page == widget.page),
                ]),
              ),
            ),
        ]),
    ]);
  }
}
