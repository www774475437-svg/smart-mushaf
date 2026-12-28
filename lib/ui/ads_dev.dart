import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'umrah.dart' show umrahNum;

/// One day of an ad: how many times it was shown and pressed, the installs, and what it cost in dollars.
class AdDay {
  final String d;
  final int seen, hits;
  final double got, cost;
  const AdDay(this.d, this.seen, this.hits, this.got, this.cost);
}

/// A campaign in the developer's Google Ads account, as the hourly script there last read it.
class AdCamp {
  final String name, status, state, end;
  final List<String> why;
  final double budget;
  final List<AdDay> days;
  const AdCamp(this.name, this.status, this.state, this.why, this.end, this.budget, this.days);

  int get seen => days.fold(0, (a, d) => a + d.seen);
  int get hits => days.fold(0, (a, d) => a + d.hits);
  double get got => days.fold(0.0, (a, d) => a + d.got);
  double get cost => days.fold(0.0, (a, d) => a + d.cost);

  /// Where the ad stands, in plain words.
  String get says {
    if (status == 'PAUSED' || state == 'PAUSED') return 'متوقف';
    if (state == 'ENDED') return 'انتهى';
    if (state == 'PENDING') return 'لم يبدأ بعد';
    if (why.any((w) => w.contains('UNDER_REVIEW'))) return 'في المراجعة عند جوجل';
    if (state == 'NOT_ELIGIBLE') return 'لا يعمل، راجع صفحة جوجل';
    if (state == 'LEARNING') return 'يعمل، وهو في مرحلة التعلّم';
    if (state == 'LIMITED') return 'يعمل، لكن ظهوره محدود';
    if (state == 'ELIGIBLE') return 'يعمل';
    return 'حالته في صفحة جوجل';
  }

  bool get runs => status != 'PAUSED' && const {'ELIGIBLE', 'LEARNING', 'LIMITED'}.contains(state) && !why.any((w) => w.contains('UNDER_REVIEW'));

  static double _n(Object? v) => v is num ? v.toDouble() : 0;

  static AdCamp of(Map m) => AdCamp(
        '${m['name'] ?? ''}',
        '${m['status'] ?? ''}',
        '${m['state'] ?? ''}',
        [for (final w in (m['why'] as List? ?? const [])) '$w'],
        '${m['end'] ?? ''}',
        _n(m['budget']),
        [
          for (final d in (m['days'] as List? ?? const []))
            if (d is Map) AdDay('${d['d'] ?? ''}', _n(d['v']).round(), _n(d['c']).round(), _n(d['i']), _n(d['m'])),
        ],
      );
}

/// «إعلان جوجل», in the developer's box alone: the numbers of his ad, which a script in his Ads account
/// (it reads and changes nothing) sends each hour to a small server that answers his account only.
class AdsDevScreen extends StatefulWidget {
  const AdsDevScreen({super.key});

  /// Numbers to draw in a test instead of asking the server.
  static (int, List<AdCamp>)? peek;
  @override
  State<AdsDevScreen> createState() => _AdsDevScreenState();
}

class _AdsDevScreenState extends State<AdsDevScreen> {
  static const _url = 'https://tibyan-ads.www774475437.workers.dev/';
  static const _page = 'https://ads.google.com/aw/campaigns?ocid=8756508669';
  int _at = 0;
  List<AdCamp> _l = const [];
  bool _busy = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = AdsDevScreen.peek;
    if (p != null) {
      _at = p.$1;
      _l = p.$2;
      _busy = false;
      return;
    }
    if (!_busy) setState(() => _busy = true);
    var ok = false;
    try {
      final t = await Cloud.I.user?.getIdToken();
      if (t != null) {
        final r = await http.get(Uri.parse(_url), headers: {'authorization': 'Bearer $t'}).timeout(const Duration(seconds: 20));
        final j = r.statusCode == 200 ? jsonDecode(utf8.decode(r.bodyBytes)) : null;
        if (j is Map) {
          _at = (j['at'] as num?)?.toInt() ?? 0;
          _l = [for (final c in (j['list'] as List? ?? const [])) if (c is Map) AdCamp.of(c)];
          ok = true;
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !ok;
    });
  }

  Future<void> _open() async {
    final ok = await launchUrl(Uri.parse(_page), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) toast(context, 'تعذّر فتح الصفحة');
  }

  String _ago() {
    final m = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(_at)).inMinutes;
    if (m < 2) return 'وصلت الأرقام الآن';
    if (m < 60) return 'وصلت الأرقام قبل ${umrahNum(m)} دقيقة';
    if (m < 48 * 60) return 'وصلت الأرقام قبل ${umrahNum(m ~/ 60)} ساعة';
    return 'وصلت الأرقام قبل ${umrahNum(m ~/ 1440)} يوم';
  }

  static String _usd(double v) => '${v.toStringAsFixed(2)}\$';
  static String _day(String d) => d.length == 10 ? '${int.tryParse(d.substring(8)) ?? ''}/${int.tryParse(d.substring(5, 7)) ?? ''}' : d;

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), face = Theme.of(context).colorScheme.surface;
    Widget box(Widget c) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: face, borderRadius: BorderRadius.circular(22)),
          child: c,
        );
    Widget tile(IconData i, String n, String label, Color tone) => Container(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
          decoration: BoxDecoration(color: face, borderRadius: BorderRadius.circular(22)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 24, color: tone),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text(n, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: tone, height: 1.2))),
            const SizedBox(height: 2),
            Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
          ]),
        );

    List<Widget> camp(AdCamp c) {
      const green = Color(0xFF2E7D5B), blue = Color(0xFF2F6C8A), gold = Color(0xFFB07A2A);
      final tiles = [
        tile(Sf.touch_app_rounded, umrahNum(c.hits), 'ضغطوا عليه', blue),
        tile(Sf.groups_rounded, umrahNum(c.seen), 'مرات الظهور', brownOf(context)),
        tile(Sf.download_rounded, umrahNum(c.got.round()), 'نزّلوا التطبيق', green),
        tile(Sf.bar_chart_rounded, c.got < 1 ? '—' : _usd(c.cost / c.got), 'كلفة التنزيل', gold),
      ];
      return [
        box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: c.runs ? green : gold)),
            const SizedBox(width: 8),
            Expanded(child: Text(tr(c.says), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5))),
          ]),
          const SizedBox(height: 4),
          Text('صُرف ${_usd(c.cost)}، والميزانية ${_usd(c.budget)} في اليوم${c.end.length == 10 && !c.end.startsWith('2037') ? '، وينتهي ${_day(c.end)}' : ''}', style: TextStyle(fontSize: 13.5, height: 1.6, color: soft)),
        ])),
        LayoutBuilder(builder: (context, b) {
          final w = (b.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
        }),
        const SizedBox(height: 12),
        if (c.days.isNotEmpty)
          box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('كل يوم وحده'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            _row(['اليوم', 'ظهر', 'ضُغط', 'نُزّل', 'صُرف'], soft, true),
            for (final d in c.days.reversed.take(math.min(30, c.days.length))) _row([_day(d.d), umrahNum(d.seen), umrahNum(d.hits), umrahNum(d.got.round()), _usd(d.cost)], null, false),
          ])),
      ];
    }

    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('إعلان جوجل')), actions: [IconButton(tooltip: tr('حدّث الأرقام'), icon: const Icon(Sf.refresh_rounded), onPressed: _busy ? null : _load)]),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, barRoom(context) + 24), children: [
        if (_busy && _l.isEmpty)
          const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
        else if (_l.isEmpty)
          box(Text(tr(_failed ? 'تعذّر الجلب، تأكد من الإنترنت' : 'لم تصل أرقام بعد. تصل وحدها كل ساعة.'), textAlign: TextAlign.center, style: TextStyle(height: 1.7, color: soft)))
        else ...[
          for (final c in _l) ...camp(c),
          Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 12), child: Text('${_ago()}${_failed ? '، وتعذّر جلب الجديد' : ''}. وجوجل تؤخّر أرقامها قليلًا.', style: TextStyle(fontSize: 12.5, height: 1.6, color: soft))),
        ],
        FilledButton(onPressed: _open, child: Text(tr('افتح صفحة الإعلان في جوجل'))),
      ]),
    );
  }

  Widget _row(List<String> t, Color? c, bool head) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          for (final x in t) Expanded(child: Text(x, textAlign: TextAlign.center, textDirection: head ? null : TextDirection.ltr, maxLines: 1, style: TextStyle(fontSize: head ? 12.5 : 14.5, color: c, fontWeight: FontWeight.w600))),
        ]),
      );
}
