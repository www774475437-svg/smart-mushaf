import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'glass_sheet.dart';
import 'page_route.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import 'ayah_sheet.dart' show LibraryScreen;
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_lines.dart' show SurahFrame;
import 'player.dart' show openNowPlaying;
import 'reader.dart' show MushafScreen;
import 'smart_tafsir.dart' show AsbabCard, AsbabScreen, SmallTag;
import 'surah_share.dart';
import 'tasmee.dart';

/// The order in which the surahs came down, as in the Egyptian standard count: the surah numbers
/// from the first revealed (العلق) to the last (النصر).
const List<int> _revealOrder = [
  96, 68, 73, 74, 1, 111, 81, 87, 92, 89, 93, 94, 103, 100, 108, 102, 107, 109, 105, 113, 114, 112, 53, 80, 97, 91, //
  85, 95, 106, 101, 75, 104, 77, 50, 90, 86, 54, 38, 7, 72, 36, 25, 35, 19, 20, 56, 26, 27, 28, 17, 10, 11, 12, 15, 6, //
  37, 31, 34, 39, 40, 41, 42, 43, 44, 45, 46, 51, 88, 18, 16, 71, 14, 21, 23, 32, 52, 67, 69, 70, 78, 79, 82, 84, 30, //
  29, 83, 2, 8, 3, 33, 60, 4, 99, 57, 47, 13, 55, 76, 65, 98, 59, 24, 22, 63, 58, 49, 66, 64, 61, 62, 48, 5, 9, 110,
];

/// The sheet of one surah, opened by a touch on its name in the mushaf.
Future<void> showSurahCard(BuildContext context, int s) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SurahCard(s: s),
  );
}

/// At its head the surah's name on the mushaf's own plate and what it is in one line; then the hearing of it whole,
/// with the watching beside it; what goes out of it (its words, a picture, a video, a voice) in one group; its
/// numbers small and in order; and the reasons of its revelation, each in the same card as in the page of that book.
class _SurahCard extends StatelessWidget {
  final int s;
  const _SurahCard({required this.s});

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final dark = isDark(context);
    final brown = brownOf(context);
    final soft = softInk(context);
    final from = q.surahStart[s], to = q.surahEndG(s);
    var words = 0;
    for (var g = from; g <= to; g++) {
      words += q.cleanWords(g).length;
    }
    final order = _revealOrder.indexOf(s) + 1;
    final p0 = q.surahPage(s), p1 = q.ayahs[to].page;
    final j0 = q.ayahs[from].juz, j1 = q.ayahs[to].juz;
    // the reasons of revelation the app holds for this surah (from the book of al-Wadi‘i, when it is in the app)
    final reasons = [for (var g = from; g <= to; g++) if (q.asbab[g] != null) g];
    final bookHere = q.asbab.isNotEmpty;
    final nav = Navigator.of(context);
    final line = dark ? Colors.white12 : const Color(0x1F3C3C43);
    // the faces on the sheet's glass are themselves a little see-through, as in the choosing of the reciter
    final face = Theme.of(context).colorScheme.surface.withValues(alpha: dark ? 0.55 : 0.80);

    Widget group(List<Widget> rows) => Material(
          color: face,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Container(height: 0.6, margin: const EdgeInsetsDirectional.only(start: 58, end: 16), color: line),
              rows[i],
            ],
          ]),
        );
    // a row of the group; it tells where it was pressed, so a small choice opens at the finger
    Widget row(IconData icon, String label, void Function(Offset at) onTap) {
      var at = Offset.zero;
      return InkWell(
        onTapDown: (d) => at = d.globalPosition,
        onTap: () => onTap(at),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(children: [
            SizedBox(width: 28, child: Icon(icon, size: 23, color: brown)),
            const SizedBox(width: 14),
            Expanded(child: Text(tr(label), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4))),
            FwdIcon(size: 18, color: soft.withValues(alpha: 0.7)),
          ]),
        ),
      );
    }

    // a small number and its name under it
    Widget cell(String label, String value) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            child: Column(children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.35, color: brown))),
              FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: TextStyle(fontSize: 11, height: 1.5, color: soft))),
            ]),
          ),
        );
    Widget three(List<Widget> c) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < c.length; i++) ...[
              if (i > 0) Container(width: 0.6, margin: const EdgeInsets.symmetric(vertical: 10), color: line),
              c[i],
            ],
          ]),
        );
    String span(int a, int b) => a == b ? ar(a) : '${ar(a)} ${tr('إلى')} ${ar(b)}';

    void go(Widget w) {
      nav.pop();
      nav.push(MaterialPageRoute(builder: (_) => w));
    }

    return OneSheet(
      initial: 0.7,
      builder: (_, ctl) => ListView(
        controller: ctl,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          Row(children: [
            const SizedBox(width: 42),
            Expanded(child: Text(surahName(s), textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: brown))),
            GlassCircle(Sf.close_rounded, size: 42, tip: tr('إغلاق'), onTap: () => nav.pop()),
          ]),
          const SizedBox(height: 12),
          // its name as the mushaf writes it, on the mushaf's plate
          IgnorePointer(
            child: SizedBox(
              height: 52,
              child: SurahFrame(s: s, col: pageColors(dark ? ReadTheme.night : ReadTheme.day), height: 52, forceNight: dark ? true : null),
            ),
          ),
          const SizedBox(height: 8),
          Text('${tr(q.surahMeccan[s] ? 'مكية' : 'مدنية')} · ${tr('آياتها')} ${ar(q.surahCount[s])}',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.6, color: soft)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: SoftButton(
                label: tr('تلاوة السورة كاملة'),
                icon: Sf.play_arrow_rounded,
                onTap: () {
                  nav.pop();
                  AudioCtl.I.playSurah(s);
                },
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 70,
              child: SoftButton(
                label: '',
                icon: CupertinoIcons.play_rectangle_fill,
                soft: true,
                tip: tr('مشاهدة'),
                onTap: () {
                  nav.pop();
                  AudioCtl.I.playSurah(s);
                  openNowPlaying(nav.context, watch: true);
                },
              ),
            ),
          ]),
          const SizedBox(height: 14),
          group([
            row(CupertinoIcons.text_bubble_fill, 'مشاركة السورة نصًا', (at) => surahWords(context, at, s, copy: false)),
            row(Sf.ios_share_rounded, 'مشاركة كصورة أو فيديو أو صوت', (_) => go(ShareSurahScreen(s: s))),
            row(Sf.copy_rounded, 'نسخ نص السورة', (at) => surahWords(context, at, s, copy: true)),
          ]),
          const SizedBox(height: 12),
          group([
            row(Sf.auto_stories_outlined, 'تفسير السورة', (_) => go(LibraryScreen(g: from))),
            row(Sf.mic_rounded, 'سمِّع السورة من حفظك', (_) => go(TasmeeScreen(page: p0, fromG: from, toG: to, rangeName: 'سورة ${surahName(s)}'))),
          ]),
          const SizedBox(height: 12),
          Material(
            color: face,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Column(children: [
                three([
                  cell('عدد الآيات', ar(q.surahCount[s])),
                  cell('عدد الكلمات', ar(words)),
                  cell(p0 == p1 ? 'الصفحة' : 'الصفحات', span(p0, p1)),
                ]),
                Container(height: 0.6, margin: const EdgeInsets.symmetric(horizontal: 12), color: line),
                three([
                  cell('ترتيبها في المصحف', ar(s)),
                  cell('ترتيبها في النزول', ar(order)),
                  cell(j0 == j1 ? 'الجزء' : 'الأجزاء', span(j0, j1)),
                ]),
              ]),
            ),
          ),
          if (bookHere || kUnfinishedOn) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 20, 6, 10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('أسباب النزول'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(tr('من «الصحيح المسند من أسباب النزول» للوادعي'), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
                  ]),
                ),
                if (reasons.length > 1) SmallTag(ar(reasons.length)),
              ]),
            ),
            if (reasons.isEmpty)
              Material(
                color: face,
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    tr(bookHere
                        ? 'لم يذكر الكتاب لهذه السورة سببًا للنزول.'
                        : 'نص الكتاب لم يُضف إلى التطبيق بعد، فلا أسباب تظهر هنا الآن.'),
                    style: const TextStyle(height: 1.8),
                  ),
                ),
              )
            else
              for (var i = 0; i < reasons.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AsbabCard(
                    key: ValueKey(reasons[i]),
                    g: reasons[i],
                    at: reasons.length > 1 ? '${ar(i + 1)} / ${ar(reasons.length)}' : null,
                    short: true,
                    onOpen: (g) {
                      nav.pop();
                      MushafScreen.open(nav.context, q.ayahs[g].page, flashG: g);
                    },
                  ),
                ),
            if (bookHere) ...[
              const SizedBox(height: 2),
              SoftButton(label: tr('كل أسباب النزول'), icon: Sf.menu_book_rounded, soft: true, height: 48, onTap: () => go(const AsbabScreen())),
            ],
          ],
        ],
      ),
    );
  }
}
