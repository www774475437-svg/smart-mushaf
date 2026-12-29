import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';

import '../services/cloud.dart';
import '../services/settings.dart';
import '../services/share.dart';
import '../services/store.dart';
import '../services/use_time.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'stats.dart';

const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// «حصادك مع القرآن»: what the reader read, heard, recited and memorized since he began with the app,
/// gathered from the numbers his own phone has kept. Nothing is sent anywhere and nothing is guessed.
class Harvest {
  /// Pages read, pages recited from memory, remembrances said, surahs memorized, minutes of listening.
  final int pages, recited, dhikr, surahs, minutes;

  /// Days on which he did any of them, and the longest run of such days.
  final int days, run;

  /// The day he read most, and how much; the first day there is a number for.
  final DateTime? best, since;
  final int bestPages;
  const Harvest({this.pages = 0, this.recited = 0, this.dhikr = 0, this.surahs = 0, this.minutes = 0, this.days = 0, this.run = 0, this.best, this.since, this.bestPages = 0});

  static DateTime? _day(String k) {
    final p = k.split('-').map(int.tryParse).toList();
    return p.length == 3 && !p.contains(null) ? DateTime(p[0]!, p[1]!, p[2]!) : null;
  }

  static Harvest now() {
    final all = <String, int>{};
    final sums = [0, 0, 0];
    DateTime? best, since;
    var top = 0;
    for (var kind = 0; kind < 3; kind++) {
      statSeries(kind).forEach((k, v) {
        final d = _day(k);
        if (v <= 0 || d == null) return;
        sums[kind] += v;
        all[k] = (all[k] ?? 0) + v;
        if (since == null || d.isBefore(since!)) since = d;
        if (kind == 0 && (v > top || (v == top && best != null && d.isAfter(best!)))) {
          top = v;
          best = d;
        }
      });
    }
    return Harvest(
        pages: sums[0], recited: sums[1], dhikr: sums[2], surahs: UserStore.I.memorized.length, minutes: UseTime.I.ls ~/ 60,
        days: all.length, run: UserStore.longestRun(all), best: best, since: since, bestPages: top);
  }

  /// A reader with next to nothing yet is not shown a page of small numbers.
  bool get worth => days >= 3 && (pages >= 10 || minutes >= 30 || recited >= 5);

  /// For the pictures only: the card shows whatever the day is.
  static bool peek = false;

  /// The card stands in the strip from the last day of December to the middle of January; the developer
  /// sees it before that, to look at it first.
  static bool get season {
    if (peek || Cloud.I.isDev) return true;
    final d = DateTime.now();
    return !d.isBefore(DateTime(2026, 12, 31)) && d.isBefore(DateTime(2027, 1, 16));
  }

  String get heard => minutes < 60
      ? countAr(minutes, 'دقيقة', 'دقيقتان', 'دقائق', 'دقيقةً', fem: true)
      : countAr((minutes / 60).round(), 'ساعة', 'ساعتان', 'ساعات', 'ساعةً', fem: true);

  /// The line of the card: the two or three that weigh most.
  String get line => [
        if (pages > 0) '${tr('القراءة')}: ${statCount(0, pages)}',
        if (minutes > 0) '${tr('الاستماع')}: $heard',
        if (days > 0) '${tr('المداومة')}: ${daysCount(days)}',
      ].join('، ');
}

/// The mark of the card: a green leaf with golden bars that rise one above another.
class HarvestMark extends StatelessWidget {
  final double width;
  const HarvestMark({super.key, this.width = 78});
  @override
  Widget build(BuildContext context) {
    final h = width / 1.586, u = width / 78;
    return Container(
      width: width,
      height: h,
      padding: EdgeInsets.fromLTRB(14 * u, 0, 14 * u, 9 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.07),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2F5A48), Color(0xFF17352A)]),
        border: Border.all(color: const Color(0xFFB8893A).withValues(alpha: 0.6), width: 0.7),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.end, children: [
          // read from the right, as the page is: the bars rise toward the left
          for (final v in const [31.0, 24.0, 18.0, 12.0, 7.0])
            Container(
              width: 6 * u,
              height: v * u,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3 * u),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1DDA6), Color(0xFFB8893A)]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The page behind the card: one tidy sheet of his numbers, which he may share as a picture.
class HarvestScreen extends StatefulWidget {
  const HarvestScreen({super.key});
  @override
  State<HarvestScreen> createState() => _HarvestScreenState();
}

class _HarvestScreenState extends State<HarvestScreen> {
  final GlobalKey _key = GlobalKey();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    UseTime.I.start().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      await Share.shareXFiles([XFile.fromData(d!.buffer.asUint8List(), mimeType: 'image/png', name: 'tibyan_quran.png')], text: 'https://tibyanalquran.com/');
    } catch (_) {
      if (mounted) toast(context, tr('تعذّرت المشاركة'));
    }
    if (mounted) setState(() => _busy = false);
  }

  String _date(DateTime d) => '${ar(d.day)} ${tr(_months[d.month - 1])}';

  Widget _row(IconData icon, Color tone, String name, String value, {String note = ''}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          TintSquare(icon, tone, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(name), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.4)),
              if (note.isNotEmpty) Text(note, style: TextStyle(fontSize: 12, color: softInk(context), fontWeight: FontWeight.w600, height: 1.4)),
            ]),
          ),
          const SizedBox(width: 10),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.4)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final h = Harvest.now();
    final cs = Theme.of(context).colorScheme;
    final soft = softInk(context), brown = brownOf(context);
    final (big, small) = statSplit(0, h.pages);
    final juz = h.pages ~/ 20;
    final rows = <Widget>[
      if (h.minutes > 0) _row(Sf.headphones_rounded, kStatActive, 'الاستماع', h.heard),
      if (h.recited > 0) _row(Sf.mic_rounded, kStatTeal, 'التسميع من الحفظ', statCount(1, h.recited)),
      if (h.surahs > 0) _row(Sf.bookmark_added_rounded, kStatAvg, 'سور محفوظة', countAr(h.surahs, 'سورة', 'سورتان', 'سور', 'سورةً', fem: true)),
      if (h.dhikr > 0) _row(Sf.wb_twilight_rounded, kStatBest, 'الأذكار', statCount(2, h.dhikr)),
      if (h.days > 0) _row(Sf.calendar_month_rounded, kStatToday, 'أيام مع القرآن والذكر', daysCount(h.days)),
      if (h.run > 1) _row(Sf.local_fire_department_rounded, kStatRun, 'أطول مداومة', daysCount(h.run)),
      if (h.best != null && h.bestPages > 1) _row(Sf.emoji_events_rounded, kStatSum, 'أكثر يوم قرأت فيه', statCount(0, h.bestPages), note: _date(h.best!)),
    ];
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('حصادك مع القرآن'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 12, 16, 16)), children: [
        RepaintBoundary(
          key: _key,
          child: Container(
            color: Theme.of(context).scaffoldBackgroundColor,
            padding: const EdgeInsets.all(4),
            child: SoftCard(
              tint: brown,
              radius: 26,
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: HarvestMark(width: 92)),
                const SizedBox(height: 14),
                Text(tr('حصاد القراءة'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: brown)),
                const SizedBox(height: 2),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(big, style: TextStyle(fontSize: small.isEmpty ? 36 : 58, fontWeight: FontWeight.w800, height: 1.1)),
                      if (small.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(small, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
                      ],
                    ]),
                  ),
                ),
                if (juz > 0)
                  Text('${tr('نحو')} ${countAr(juz, 'جزء', 'جزأين', 'أجزاء', 'جزءًا')}',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: soft, height: 1.6)),
                if (h.since != null)
                  Text('${tr('منذ بدأت مع تبيان')}، ${_date(h.since!)}',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: soft, height: 1.7)),
                const SizedBox(height: 14),
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, indent: 50, color: cs.onSurface.withValues(alpha: 0.07)),
                  r,
                ],
                const SizedBox(height: 14),
                Text(tr('قليل دائم خير من كثير منقطع.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: brown, height: 1.7)),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.asset('assets/images/logo.png', width: 20, height: 20)),
                  const SizedBox(width: 7),
                  Text(tr('تبيان القرآن'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
                ]),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SoftButton(label: tr('مشاركة كصورة'), icon: Sf.ios_share_rounded, onTap: _busy ? null : _share),
        const SizedBox(height: 10),
        Text(tr('هذه الأرقام من هاتفك وحده، ولا يراها أحد حتى تشاركها أنت.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
      ]),
    );
  }
}
