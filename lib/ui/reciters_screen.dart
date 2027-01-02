import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart' show HapticFeedback;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/reciter_quality.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hints.dart';
import 'listen.dart' show ReciterMark;
import 'reader.dart' show AudioBar;
import 'listen_way.dart';
import 'watch_kit.dart' show ReciterDots, ReciterDotsKey;

/// The face of the cards the reciters stand in, on the sheet and on the page alike.
Color reciterCard(BuildContext c) => Theme.of(c).colorScheme.surface.withValues(alpha: isDark(c) ? 0.55 : 0.86);

/// The kind in brackets after a reciter's name: مرتل, مجود, معلم, آية بآية, or his riwaya when not حفص.
String reciterStyle(Reciter r) {
  if (r.perAyah && !r.id.startsWith('tr:')) return 'آية بآية';
  final k = Reciters.I.kindOf(r);
  final st = k == null || k.isEmpty ? Reciters.styleOf(r) : k.replaceFirst('المصحف المجود', 'مجود').replaceFirst('المصحف المعلم', 'معلم').replaceAll(' - ', '، ');
  return Reciters.isHafs(r) ? st : '$st، ${Reciters.riwayaOf(r).split(' ').first}';
}

/// The three places of the reciters, side by side wherever they are chosen (asked 2027-01-01): all of them, those whose
/// recording is strong, and the other riwayat.
const List<String> kReciterTabs = ['القرّاء', 'الجودة', 'الروايات'];

/// The same riwaya under one name, however the source writes it (by which way, with two spaces…).
String riwayaGroup(Reciter r) => Reciters.riwayaOf(r).replaceAll(RegExp(r'\s+'), ' ').replaceFirst('برواية ', '').split(' من طريق').first.split(' -').first.trim();

/// A reciter in his stronger copy, as he stands in «الجودة».
class StrongCopy {
  final Reciter r;
  const StrongCopy(this.r);
}

/// What each of the three places holds: a word is a heading, the rest are rows. No recitation stands twice in a part.
List<Object> reciterTab(int tab) {
  final rs = Reciters.I;
  final whole = [for (final r in rs.all) if (!rs.isTwin(r) && !rs.timed.any((t) => t.readNo == r.readNo)) r];
  if (tab == 1) {
    final l = <(int, Object, Reciter)>[
      for (final r in [...rs.timed, ...whole])
        if ((r.kbps ?? 0) >= kStrongKbps && !kDullReads.contains(r.readNo)) (r.kbps!, r, r),
      for (final r in rs.timed)
        if (r.strongCopy != null && r.strongCopy!.$2 >= kStrongKbps) (r.strongCopy!.$2, StrongCopy(r), r),
    ];
    l.sort((a, b) {
      final q = b.$1.compareTo(a.$1);
      return q != 0 ? q : normalizeAr(a.$3.name).compareTo(normalizeAr(b.$3.name));
    });
    final hafs = [for (final x in l) if (Reciters.isHafs(x.$3)) x.$2], other = [for (final x in l) if (!Reciters.isHafs(x.$3)) x.$2];
    return [
      if (hafs.isNotEmpty) ...['حفص عن عاصم', ...hafs],
      if (other.isNotEmpty) ...['روايات أخرى', ...other],
    ];
  }
  if (tab == 2) {
    final groups = <String, List<Reciter>>{};
    for (final r in [...rs.timed, ...whole]) {
      if (!Reciters.isHafs(r)) groups.putIfAbsent(riwayaGroup(r), () => []).add(r);
    }
    // the two most read first, then whichever has more
    int rank(String n) => n.startsWith('ورش') ? 0 : (n.startsWith('قالون') ? 1 : 2);
    final names = groups.keys.toList()
      ..sort((a, b) {
        final k = rank(a).compareTo(rank(b));
        return k != 0 ? k : groups[b]!.length.compareTo(groups[a]!.length);
      });
    return [
      for (final n in names) ...['رواية $n', ...groups[n]!..sort((a, b) => normalizeAr(a.name).compareTo(normalizeAr(b.name)))],
    ];
  }
  final front = rs.front;
  final seen = {for (final r in front) r.id};
  final said = <String>{for (final r in front) '${normKept(r.name)}|${reciterStyle(r)}'};
  // two recordings of one reciter under one name and one kind: the lighter stands here, the stronger in «الجودة»
  List<Reciter> once(Iterable<Reciter> l) {
    final v = l.toList()..sort((a, b) => (a.kbps ?? 0).compareTo(b.kbps ?? 0));
    final keep = {for (final r in v) if (seen.add(r.id) && (r.custom || said.add('${normKept(r.name)}|${reciterStyle(r)}'))) r.id};
    return [for (final r in l) if (keep.contains(r.id)) r];
  }

  final stars = {for (final r in favFirst(rs.everything)) if (favReciterIds().contains(r.id) && r.id != kMukhtasarId) r.id: r}.values;
  final flow = once([if (!rs.timed.any((t) => t.id == rs.hajuri.id)) rs.hajuri, ...rs.timed.where(Reciters.isHafs)]);
  final plain = once(whole.where(Reciters.isHafs));
  return [
    if (stars.isNotEmpty) ...['المفضّلون', ...stars],
    'المقدَّمون', ...front,
    if (flow.isNotEmpty) ...['تلاوة متصلة بلا توقف (مع تظليل الآية)', ...flow],
    if (plain.isNotEmpty) ...['سورة كاملة', ...plain],
    'آية بآية (تصلح لتكرار الآية للحفظ)', ...rs.perAyah,
    if (rs.custom.isNotEmpty) ...['أضفتها أنت', ...rs.custom],
  ];
}

/// The widgets of one of the three places, the same on the sheet and on the page. [row] makes the row of a reciter;
/// its second word is true for his stronger copy.
List<Widget> reciterTabRows(BuildContext context, int tab, Widget Function(Reciter r, bool strong) row) {
  final rs = Reciters.I, items = reciterTab(tab), soft = softInk(context);
  Widget note(String t) => Padding(padding: const EdgeInsets.fromLTRB(10, 4, 10, 0), child: Text(tr(t), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)));
  return [
    if (tab == 0) note('اضغط مطوّلًا على القارئ لترى جودة تسجيله.'),
    if (tab == 1) note('من تسجيله قوي. الرقم هو الجودة: كلما زاد كان الصوت أنقى، والحجم أكبر.'),
    if (tab != 1) const ReciterDotsKey(),
    if (rs.loadingTimed || rs.loadingAll) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
    for (final (i, it) in items.indexed)
      if (it is String)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 20, 10, 8),
          child: Text(tr(it), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: soft)),
        )
      else
        ReciterCardRow(
          first: i == 0 || items[i - 1] is String,
          last: i == items.length - 1 || items[i + 1] is String,
          child: it is StrongCopy ? row(it.r, true) : row(it as Reciter, false),
        ),
    // the whole list did not come: a word, and the way to ask for it again
    if (rs.all.isEmpty && !rs.loadingAll && rs.allError != null)
      Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Text(tr(rs.allError!), textAlign: TextAlign.center, style: TextStyle(height: 1.7, color: soft)),
          const SizedBox(height: 10),
          SoftButton(soft: true, label: tr('أعد المحاولة'), onTap: () => rs.loadAll(force: true)),
        ]),
      ),
  ];
}

/// خفيفة, جيدة or قوية.
String qualityWord(Reciter r, int k) => k >= kStrongKbps && !kDullReads.contains(r.readNo) ? 'قوية' : (k >= 112 ? 'جيدة' : 'خفيفة');

/// The number of a recitation's quality, as it stands in a row.
class KbpsMark extends StatelessWidget {
  final int k;
  const KbpsMark(this.k, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        margin: const EdgeInsetsDirectional.only(end: 2),
        decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Text('$k', style: TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w800, color: brownOf(context))),
      );
}

/// A long press on a reciter: the quality of his recording in a number, what an hour of it takes, and, for who has the
/// same recording in a cleaner copy, which of the two he hears (the light one unless he chooses).
Future<void> showReciterQuality(BuildContext context, Reciter r) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => ListenableBuilder(
      listenable: Reciters.I,
      builder: (ctx, _) {
        final soft = softInk(ctx), brown = brownOf(ctx), rs = Reciters.I;
        final k = r.kbps, hq = r.strongCopy, strong = hq != null && rs.strongIds.contains(r.id);
        String hour(int k) => '${tr('الساعة نحو')} ${(k * 0.45).round()} ${tr('ميغا')}';
        Widget way(String name, int k, bool on) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  HapticFeedback.selectionClick();
                  rs.setStrong(r.id, on);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(width: 2, color: strong == on ? brown : soft.withValues(alpha: 0.25))),
                  child: Row(children: [
                    Icon(strong == on ? Sf.check_circle_rounded : Sf.radio_button_off_rounded, size: 24, color: strong == on ? brown : soft),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(name), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        Text(hour(k), style: TextStyle(fontSize: 12.5, color: soft)),
                      ]),
                    ),
                    KbpsMark(k),
                  ]),
                ),
              ),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(r.name.split('(').first.trim(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text('${tr(reciterStyle(r))} • ${Reciters.riwayaOf(r)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.6, color: soft)),
              const SizedBox(height: 14),
              if (hq != null && k != null) ...[
                way('الأخف', k, false),
                way('الأقوى', hq.$2, true),
                Text(tr('التسجيل نفسه. والسورة التي نزّلتها من قبل تبقى على جودتها حتى تحذفها وتنزّلها من جديد.'),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
              ] else if (k != null) ...[
                Text('$k', textAlign: TextAlign.center, style: TextStyle(fontSize: 44, height: 1.2, fontWeight: FontWeight.w800, color: brown)),
                Text('${tr('جودة')} ${tr(qualityWord(r, k))} • ${hour(k)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, color: soft)),
              ] else
                Text(tr('لم تُعرف جودة هذا التسجيل بعد.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, color: soft)),
              const SizedBox(height: 14),
              SoftButton(
                height: 50,
                icon: Sf.play_arrow_rounded,
                label: tr('استمع'),
                onTap: () {
                  final a = AudioCtl.I;
                  // the surah he is in, if this reciter has it; else his first
                  final s = a.active && a.surahPlaying != null && r.hasSurah(a.surahPlaying!) ? a.surahPlaying! : [for (var i = 1; i <= 114; i++) i].firstWhere(r.hasSurah, orElse: () => 1);
                  Navigator.pop(ctx);
                  a.noAsk = true;
                  a.playSurah(s, reciter: r);
                },
              ),
            ]),
          ),
        );
      },
    ),
  );
}

String reciterKind(Reciter r) => r.sub.isNotEmpty ? r.sub : (r.perAyah ? 'آية بآية' : 'سورة كاملة');

/// The reciters to choose from, and with [q] those found by it: the one list that «اختيار التلاوة» and
/// the page «القرّاء» both show, so a search gives the same rows in both. The same voice is listed once:
/// a recitation the app times word by word stands for the same reciter's plain copy of it, for his
/// ayah-by-ayah copy and for his teaching mushaf; his other kinds (the mujawwad) keep their rows.
List<Reciter> recitersFound(String q) {
  final rs = Reciters.I;
  final seen = <String>{};
  final list = <Reciter>[];
  for (final r in [rs.hajuri, ...rs.timed, ...rs.perAyah, ...rs.custom, if (q.isNotEmpty) ...rs.all]) {
    if (rs.isTwin(r)) continue;
    // in a search each of his recitations has its own row, told apart by its kind; the same recitation
    // from two sources shows once
    final key = q.isNotEmpty ? '${normKept(r.name)}|${reciterKind(r)}' : normKept(r.name.split('(').first.trim());
    if (r.custom || seen.add(key)) list.add(r);
  }
  // the recitations timed word by word (the green dot) come first, then the rest, each part by name
  int timedFirst(Reciter r) => ReciterDots.weighed(r) ? 0 : (ReciterDots.timed(r) ? 1 : 2);
  list.sort((a, b) {
    final t = timedFirst(a).compareTo(timedFirst(b));
    return t != 0 ? t : normalizeAr(a.name).compareTo(normalizeAr(b.name));
  });
  if (q.isEmpty) return list;
  final want = normalizeAr(q);
  return [for (final r in list) if (normalizeAr(r.name).contains(want)) r];
}

/// The two ways of listening to a reciter, side by side: over the network, or kept on the phone.
void reciterWays(BuildContext context, Reciter r, {required VoidCallback onNet}) {
  showListenWays(
    context,
    title: Reciters.I.label(r),
    sub: tr(reciterKind(r)),
    keepNote: 'المصحف كاملًا أو سورًا تختارها',
    onNet: onNet,
    onKeep: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReciterSurahsScreen(r: r))),
    onSample: () {
      final s = [for (var i = 1; i <= 114; i++) i].firstWhere(r.hasSurah, orElse: () => 1);
      AudioCtl.I.noAsk = true;
      AudioCtl.I.playSurah(s, reciter: r);
      toast(context, 'عيّنة: ${Reciters.I.label(r)} • سورة ${surahName(s)}');
    },
  );
}

/// A reciter's row, the same wherever reciters are listed: his round mark, his name with the kind of
/// the recitation after it, the dots of what is timed, the mark of downloading, and beside it the mark
/// that opens his own page.
class ReciterRow extends StatelessWidget {
  final Reciter r;
  final VoidCallback onTap;

  /// The mark of downloading: the ways of listening to him.
  final VoidCallback onDownload;

  /// A press on his round mark (a short hearing of him), where the page offers one.
  final VoidCallback? onMark;

  /// The number of its quality written in the row; [strong]: the row is his stronger copy.
  final int? kbps;
  final bool strong;
  const ReciterRow({super.key, required this.r, required this.onTap, required this.onDownload, this.onMark, this.kbps, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final sel = Reciters.I.currentId == r.id && (!strong || Reciters.I.strongIds.contains(r.id));
    final tone = brownOf(context);
    final soft = softInk(context);
    final mark = ReciterMark(r.name, on: sel);
    // three marks stand in the row now, so each keeps a narrow place of its own and the name keeps its line
    Widget mini(String tip, Widget icon, VoidCallback f) => Tooltip(
          message: tr(tip),
          child: InkResponse(
            radius: 22,
            onTap: f,
            child: SizedBox(width: 32, height: 44, child: Center(child: icon)),
          ),
        );
    Widget small(String tip, IconData icon, VoidCallback f) => mini(tip, Icon(icon, size: 23, color: sel ? tone : soft), f);
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 6),
      horizontalTitleGap: 12,
      leading: onMark == null ? mark : InkWell(customBorder: const CircleBorder(), onTap: onMark, child: mark),
      // the name, and after it, a little smaller, what kind of recitation it is: (مرتل) (مجود)…
      title: Text.rich(
        TextSpan(children: [
          TextSpan(text: r.name.split('(').first.trim()),
          // not said twice where the line under the name says the same
          if (reciterStyle(r) != reciterKind(r)) TextSpan(text: ' (${reciterStyle(r)})', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: sel ? tone : soft)),
        ]),
        style: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, fontSize: 16.5, color: sel ? tone : null),
      ),
      // in «الجودة» the number takes room of the line: the riwaya alone is said there
      subtitle: Text(tr(kbps != null ? Reciters.riwayaOf(r) : reciterKind(r)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (kbps != null) KbpsMark(kbps!) else ReciterDots(r),
        small('الاستماع والتنزيل', Sf.download_for_offline_outlined, onDownload),
        // between the two: his star. A reciter he stars goes up to the head of the list, and the star stays here,
        // filled (asked 2026-12-31)
        ReciterStar(r.id),
        small('صفحة القارئ', Sf.info_outline_rounded, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReciterSurahsScreen(r: r)))),
        if (r.custom) small('حذف', Sf.delete_outline_rounded, () => Reciters.I.removeCustom(r.id)),
      ]),
      onTap: onTap,
      onLongPress: () => showReciterQuality(context, r),
    );
  }
}

/// One row of a card of reciters. The rows of a long list are built only as they come into sight, so
/// each carries its own piece of the card: round corners on the first and the last, a line between.
class ReciterCardRow extends StatelessWidget {
  final bool first, last;

  /// Where the line above it begins.
  final double indent;
  final Widget child;
  const ReciterCardRow({super.key, required this.first, required this.last, this.indent = 74, required this.child});
  @override
  Widget build(BuildContext context) => Material(
        color: reciterCard(context),
        borderRadius: BorderRadius.vertical(top: Radius.circular(first ? 26 : 0), bottom: Radius.circular(last ? 26 : 0)),
        clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!first) Divider(height: 1, indent: indent, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4)),
          child,
        ]),
      );
}

class RecitersScreen extends StatefulWidget {
  final bool pick;
  const RecitersScreen({super.key, this.pick = false});
  @override
  State<RecitersScreen> createState() => _RecitersScreenState();
}

class _RecitersScreenState extends State<RecitersScreen> {
  String q = '';

  void _choose(Reciter r) {
    Reciters.I.select(r.id);
    toast(context, 'اخترت: ${Reciters.I.label(r)}');
  }

  /// A short hearing of the reciter, without choosing him and without leaving the page.
  void _sample(Reciter r) {
    final s = [for (var i = 1; i <= 114; i++) i].firstWhere(r.hasSurah, orElse: () => 1);
    AudioCtl.I.noAsk = true;
    AudioCtl.I.playSurah(s, reciter: r);
    toast(context, 'عيّنة: ${Reciters.I.label(r)} • سورة ${surahName(s)}');
  }

  /// The two ways of listening to a reciter, side by side.
  void _open(Reciter r) => reciterWays(context, r, onNet: () {
        AudioCtl.I.wayAsked(r);
        _choose(r);
      });

  /// What a search found: the very rows «اختيار التلاوة» shows for the same words.
  List<Widget> _found() => [
        const ReciterDotsKey(),
        ..._rows(recitersFound(q)),
        if (Reciters.I.loadingAll) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
      ];

  Widget _tile(Reciter r) => ReciterRow(r: r, onTap: () => _open(r), onDownload: () => _open(r), onMark: () => _sample(r));

  /// A run of reciters in one card.
  List<Widget> _rows(Iterable<Reciter> l) {
    final v = l.toList();
    return [for (var i = 0; i < v.length; i++) ReciterCardRow(first: i == 0, last: i == v.length - 1, child: _tile(v[i]))];
  }

  /// A row of one of the three places; the stronger copy is chosen with its reciter.
  Widget _row(int tab, Reciter r, bool strong) {
    void go(VoidCallback f) {
      if (strong) Reciters.I.setStrong(r.id, true);
      f();
    }

    return ReciterRow(
      r: r,
      strong: strong,
      kbps: tab == 1 ? (strong ? r.strongCopy!.$2 : r.kbps) : null,
      onTap: () => go(() => _open(r)),
      onDownload: () => go(() => _open(r)),
      onMark: () => go(() => _sample(r)),
    );
  }

  @override
  void initState() {
    super.initState();
    // all the reciters, from the start: the whole list is asked for when the page opens
    WidgetsBinding.instance.addPostFrameCallback((_) => Reciters.I.loadAll());
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: GlassAppBar(
          title: Text(tr('القرّاء')),
          bottom: GlassTabs([for (final t in kReciterTabs) tr(t)]),
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([Reciters.I, AppSettings.I]),
          builder: (context, _) {
            final rs = Reciters.I;
            const pad = EdgeInsets.fromLTRB(16, 0, 16, 30);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: tr('ابحث في جميع القرّاء…'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      filled: true,
                      fillColor: reciterCard(context),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                    onChanged: (v) {
                      setState(() => q = v.trim());
                      // a search looks through every reciter, not only the ones on this page
                      if (q.isNotEmpty) rs.loadAll();
                    },
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // while searching, the three show the same: every reciter that matches
                      for (var t = 0; t < kReciterTabs.length; t++)
                        ListView(key: PageStorageKey('reciters$t'), padding: pad, children: q.isNotEmpty ? _found() : reciterTabRows(context, t, (r, strong) => _row(t, r, strong))),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The star of a reciter, as it stands in his row: hollow until pressed, then filled, and he goes to the head of the
/// lists. The same mark wherever a reciter is shown with a place for it (the rows, and under the Wi-Fi mark of the
/// large player).
class ReciterStar extends StatelessWidget {
  final String id;
  final double size;
  final double width, height;
  const ReciterStar(this.id, {super.key, this.size = 24, this.width = 32, this.height = 44});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final on = favReciterIds().contains(id);
        return Tooltip(
          message: tr(on ? 'إزالة من المفضّلين' : 'إضافة إلى المفضّلين'),
          child: InkResponse(
            radius: 22,
            onTap: () {
              toggleFavReciter(id);
              toast(context, tr(on ? 'أُزيل من المفضّلين' : 'أُضيف إلى المفضّلين، وصعد إلى أعلى القائمة'));
            },
            child: SizedBox(
              width: width,
              height: height,
              child: Center(child: Icon(on ? Sf.star_rounded : Sf.star_border_rounded, size: size, color: on ? const Color(0xFFC9A24A) : const Color(0xFFC9A24A).withValues(alpha: 0.8))),
            ),
          ),
        );
      },
    );
  }
}

/// [l] with the reciters he starred first, the newest star at the head, and the rest as they were.
List<Reciter> favFirst(Iterable<Reciter> l) {
  final ids = favReciterIds();
  if (ids.isEmpty) return l.toList();
  final v = l.toList();
  return [
    for (final id in ids)
      for (final r in v)
        if (r.id == id) r,
    for (final r in v)
      if (!ids.contains(r.id)) r,
  ];
}

/// The reciters the listener marked as his own.
List<String> favReciterIds() => AppSettings.I.textOf('favRec').split('\n').where((e) => e.isNotEmpty).toList();

void toggleFavReciter(String id) {
  final l = favReciterIds();
  if (!l.remove(id)) l.insert(0, id);
  AppSettings.I.setText('favRec', l.join('\n'));
}

class FavReciterButton extends StatelessWidget {
  final String id;
  const FavReciterButton(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final on = favReciterIds().contains(id);
        return IconButton(
          tooltip: on ? 'إزالة من المفضّلين' : 'إضافة إلى المفضّلين',
          icon: Icon(on ? Sf.star_rounded : Sf.star_border_rounded, color: on ? const Color(0xFFC9A24A) : null),
          onPressed: () {
            toggleFavReciter(id);
            toast(context, on ? 'أُزيل من المفضّلين' : 'أُضيف إلى المفضّلين');
          },
        );
      },
    );
  }
}

/// The page of one reciter: his name, play and shuffle, then every surah with a mark to listen to it
/// over the network and a mark to download it for listening without it.
class ReciterSurahsScreen extends StatelessWidget {
  final Reciter r;
  const ReciterSurahsScreen({super.key, required this.r});

  Future<void> _all(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassDialog(
        title: Text(tr('تنزيل المصحف كاملًا')),
        content: Text(tr('تُنزَّل السور كلها واحدة بعد الأخرى لتسمعها بلا إنترنت. يأخذ ذلك وقتًا ومساحة كبيرة، فالأفضل أن يكون على الواي فاي. أبقِ التطبيق مفتوحًا حتى ينتهي.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('نزّل'))),
        ],
      ),
    );
    if (ok != true) return;
    final a = AudioCtl.I;
    for (var s = 1; s <= 114; s++) {
      if (r.hasSurah(s) && !a.isSurahDownloaded(r, s)) await a.downloadSurah(r, s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    final name = Reciters.I.label(r);
    void play(int s) {
      // the surah first: chosen before it, he would be asked for the surah now heard too
      AudioCtl.I.playSurah(s, reciter: r);
      Reciters.I.select(r.id);
    }

    return Scaffold(
      appBar: GlassAppBar(actions: [FavReciterButton(r.id), const SizedBox(width: 4)]),
      body: Stack(children: [
        ListenableBuilder(
        listenable: AudioCtl.I,
        builder: (context, _) {
          final a = AudioCtl.I;
          final have = [for (var s = 1; s <= 114; s++) if (r.hasSurah(s)) s];
          return ListView.builder(
            // while something is recited the last surahs keep clear of the strip of the player
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + (a.active ? 96 : 30)),
            itemCount: 115,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(name, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.4)),
                    const SizedBox(height: 14),
                    Center(
                      child: Container(
                        width: 104,
                        height: 104,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cs.surface,
                          border: Border.all(color: brown.withValues(alpha: 0.25), width: 2),
                          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 5))],
                        ),
                        child: Icon(Sf.mic_rounded, color: brown, size: 46),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (r.sub.isNotEmpty) Text(r.sub, textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13.5)),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(
                        child: SoftButton(
                          height: 52,
                          icon: Sf.play_arrow_rounded,
                          label: tr('تشغيل'),
                          onTap: have.isEmpty ? null : () => play(have.first),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SoftButton(
                          height: 52,
                          soft: true,
                          icon: Sf.shuffle_rounded,
                          label: tr('عشوائي'),
                          onTap: have.isEmpty ? null : () => play(have[DateTime.now().microsecondsSinceEpoch % have.length]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    Row(children: [
                      Expanded(child: Text(tr('قائمة السور'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                      TextButton.icon(
                        onPressed: () => _all(context),
                        icon: const Icon(Sf.download_for_offline_rounded, size: 20),
                        label: Text(tr('تحميل الكل')),
                      ),
                    ]),
                  ]),
                );
              }
              final s = i;
              final has = r.hasSurah(s);
              final key = '${r.id}|$s';
              final prog = a.downloads[key];
              final done = has && a.isSurahDownloaded(r, s);
              final now = a.active && a.surahPlaying == s && a.playingReciter?.id == r.id;
              final first = s == 1, last = s == 114;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Material(
                  color: cs.surface,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(first ? 26 : 0), bottom: Radius.circular(last ? 26 : 0))),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: has ? () => play(s) : () => showNoSurahNotice(context),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(18, 6, 8, 6),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(surahName(s),
                                  style: TextStyle(fontSize: 17, fontWeight: now ? FontWeight.w800 : FontWeight.w600, color: !has ? soft : (now ? brown : null), height: 1.5)),
                              if (!has)
                                Text(tr('غير متوفرة'), style: TextStyle(fontSize: 12, color: soft))
                              else if (done)
                                Text(tr('محمّلة • تعمل بدون إنترنت'), style: TextStyle(fontSize: 12, color: soft)),
                            ]),
                          ),
                          if (!has)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Icon(Sf.volume_off_rounded, size: 22, color: soft),
                            ),
                          if (has) ...[
                            // the download, or its progress, or its removal once it is on the phone
                            if (prog != null)
                              Padding(
                                padding: const EdgeInsets.all(11),
                                child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(value: prog, strokeWidth: 3)),
                              )
                            else if (done)
                              IconButton(tooltip: tr('احذفها من الجوال'), icon: Icon(Sf.check_circle_rounded, color: keptGreen(isDark(context))), onPressed: () => a.deleteSurah(r, s))
                            else
                              IconButton(
                                tooltip: tr('تنزيل'),
                                icon: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(color: brown, shape: BoxShape.circle),
                                  child: const Icon(Sf.arrow_downward_rounded, color: Colors.white, size: 19),
                                ),
                                onPressed: () => a.downloadSurah(r, s),
                              ),
                            // listening over the network, with no download
                            IconButton(
                              tooltip: tr('استماع'),
                              icon: WaitRim(on: now && a.waiting, got: now ? a.bringing : null, radius: 18, dark: isDark(context), child: Padding(padding: const EdgeInsets.all(2), child: Icon(now && a.playing ? Sf.pause_rounded : Sf.play_arrow_rounded, color: now ? brown : soft, size: 30))),
                              onPressed: () {
                                if (now) {
                                  a.toggle();
                                } else {
                                  play(s);
                                }
                              },
                            ),
                          ],
                        ]),
                      ),
                      if (!last) Divider(height: 1, indent: 18, color: cs.outlineVariant.withValues(alpha: 0.4)),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      ),
        // the strip of the player, here as on «استمع»: over the bar while something is recited
        Positioned(left: 0, right: 0, bottom: MediaQuery.of(context).padding.bottom + 4, child: const AudioBar()),
      ]),
    );
  }
}
