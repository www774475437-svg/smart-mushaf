import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../services/promo.dart';
import '../services/readers.dart';
import '../services/refs.dart';
import '../services/tr.dart';
import '../services/umrah_pts.dart';
import 'browse_kit.dart' show SoftCard, brownOf, softInk;
import 'common.dart';
import 'durar_forum.dart' show DmScreen;
import 'glass_sheet.dart';
import 'page_route.dart';
import 'readers_dev.dart' show kGuestGreen, openReader;
import 'umrah.dart' show UmrahPeople, umrahNum;

/// One who takes part in the contest, opened by the developer: his score and where it came from, who invited him,
/// who joined by his link, and how he uses the app. For the developer alone: the rules of the store give no one
/// else another's points.
class Entrant {
  final String name, land, id;
  final int at, joins, opens;

  /// His paper of points: p the sum, and of each kind the last day it was earned (a, t, l, q, x, z), s days in a row.
  final Map<String, int> pts;

  /// Who invited him, and those who joined by him, the newest first: name, land, when, id.
  final String by;
  final List<(String, String, int, String)> guests;
  final ReaderUse? use;
  const Entrant({required this.name, this.land = '', this.id = '', this.at = 0, this.joins = 0, this.opens = 0, this.pts = const {}, this.by = '', this.guests = const [], this.use});

  int get own => pts['p'] ?? 0;
  int get byLink => joins * UmrahPts.invite;
  int get score => byLink + own;

  /// For the pictures only.
  static Entrant? peek;

  static int _n(Object? v) => v is num ? v.toInt() : 0;

  static Future<Entrant?> read((String, String, String) e) async {
    if (peek != null) return peek;
    final id = e.$3;
    if (id.isEmpty) return null;
    try {
      final db = FirebaseFirestore.instance;
      final me = await Future.wait([
        db.collection('umrah').doc(id).get(),
        db.collection('umrahPts').doc(id).get(),
        db.collection('umrahBy').doc(id).get(),
      ]);
      final m = me[0].data() ?? const <String, dynamic>{};
      final code = '${m['r'] ?? ''}'.trim(), mark = '${me[2].data()?['r'] ?? ''}'.trim();
      Future<T?> soft<T>(Future<T> f) async {
        try {
          return await f;
        } catch (_) {
          return null;
        }
      }

      String called(Map<String, dynamic> x) => Refs.label('${x['n'] ?? ''}', _n(x['k']));
      // who invited him: a link of the developer's by its name, or the one whose mark it is
      Future<String> inviter() async {
        if (mark.isEmpty) return '';
        if (isDevMark(mark)) {
          await soft(DevLinks.I.load());
          final n = DevLinks.I.nameOf(mark);
          return n.isEmpty ? 'رابطك أنت' : 'رابطك: $n';
        }
        final q = await soft(db.collection('umrah').where('r', isEqualTo: mark).limit(1).get());
        return q == null || q.docs.isEmpty ? 'رمز $mark' : called(q.docs.first.data());
      }

      Future<List<(String, String, int, String)>> came() async {
        if (code.isEmpty) return const [];
        final q = await soft(db.collection('umrahBy').where('r', isEqualTo: code).limit(100).get());
        if (q == null) return const [];
        final l = [...q.docs]..sort((a, b) => _n(b.data()['at']).compareTo(_n(a.data()['at'])));
        final who = await Future.wait([for (final d in l.take(30)) soft(db.collection('umrah').doc(d.id).get())]);
        return [
          for (final (i, d) in who.indexed)
            if (d?.data() != null) (called(d!.data()!), '${d.data()!['c'] ?? ''}'.trim(), _n(l[i].data()['at']), d.id),
        ];
      }

      Future<ReaderUse?> used() async {
        final q = await soft(db.collection('use').where('u', isEqualTo: id).limit(4).get());
        if (q == null || q.docs.isEmpty) return null;
        final l = [for (final d in q.docs) if (d.data()['o'] != 'link') ReaderUse.of(d.id, d.data())]..sort((a, b) => b.at.compareTo(a.at));
        return l.firstOrNull;
      }

      final (seen, by, guests, use) = await (code.isEmpty ? Future.value(null) : soft(db.collection('refs').doc(code).get()), inviter(), came(), used()).wait;
      return Entrant(
        name: m.isEmpty ? e.$1 : called(m),
        land: '${m['c'] ?? e.$2}'.trim(),
        id: id,
        at: _n(m['at']),
        joins: _n(seen?.data()?['j']),
        opens: _n(seen?.data()?['o']),
        pts: {for (final x in (me[1].data() ?? const <String, dynamic>{}).entries) x.key: _n(x.value)},
        by: by,
        guests: guests,
        use: use,
      );
    } catch (_) {
      return null;
    }
  }
}

Future<void> openEntrant(BuildContext context, (String, String, String) e) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => OneSheet(builder: (c, sc) => _EntrantBody(e, sc, context)),
    );

class _EntrantBody extends StatefulWidget {
  final (String, String, String) e;
  final ScrollController sc;
  final BuildContext under;
  const _EntrantBody(this.e, this.sc, this.under);
  @override
  State<_EntrantBody> createState() => _EntrantBodyState();
}

class _EntrantBodyState extends State<_EntrantBody> {
  Entrant? _m;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_busy) setState(() => _busy = true);
    final v = await Entrant.read(widget.e);
    if (mounted) {
      setState(() {
        _m = v;
        _busy = false;
      });
    }
  }

  static int get _today {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/ 86400000;
  }

  static String _ago(int day) {
    if (day <= 0) return 'لم يفعلها بعد';
    final n = _today - day;
    return n <= 0 ? 'آخرها اليوم' : n == 1 ? 'آخرها أمس' : n == 2 ? 'آخرها قبل يومين' : 'آخرها قبل ${ar(n)} ${n <= 10 ? 'أيام' : 'يومًا'}';
  }

  Widget _head(String t, {String n = ''}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Expanded(child: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: brownOf(context)))),
          if (n.isNotEmpty) Text(n, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: softInk(context))),
        ]),
      );

  /// What it is, a small word under it, and the points of it at the end.
  Widget _line(String a, String sub, String b, {Color? tone, bool dim = false}) {
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a, style: TextStyle(fontSize: 14.5, height: 1.5, fontWeight: FontWeight.w700, color: dim ? soft : null)),
            if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12.5, height: 1.5, color: soft)),
          ]),
        ),
        const SizedBox(width: 12),
        Text(b, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: dim ? soft : tone ?? brownOf(context))),
      ]),
    );
  }

  Widget _card(List<Widget> l) => SoftCard(
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in l.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07)),
            w,
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final m = _m;
    final bottom = MediaQuery.paddingOf(context).bottom + 20;
    if (m == null) {
      return ListView(controller: widget.sc, padding: EdgeInsets.fromLTRB(16, 0, 16, bottom), children: [
        SheetHeader(title: widget.e.$1, onClose: () => Navigator.pop(context)),
        const SizedBox(height: 70),
        if (_busy)
          const Center(child: CircularProgressIndicator())
        else ...[
          Text(tr('تعذّر الإحضار. تأكد من الإنترنت.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, color: soft)),
          const SizedBox(height: 14),
          Center(child: SizedBox(width: 180, child: SoftButton(label: tr('أعد المحاولة'), icon: Sf.refresh_rounded, onTap: _load))),
        ],
      ]);
    }
    final p = m.pts;
    int d(String k) => p[k] ?? 0;
    final gate = math.max(1, PromoStore.I.gate * 1000);
    final left = gate - m.score;
    final run = d('a') >= _today - 1 ? d('s') : 0;
    Widget kind(String name, int each, String k) => _line(name, _ago(d(k)), '+${umrahNum(each)} لليوم', dim: d(k) <= 0);
    final use = m.use;
    return ListView(controller: widget.sc, padding: EdgeInsets.fromLTRB(16, 0, 16, bottom), children: [
      SheetHeader(title: m.name, sub: m.land.isEmpty ? null : m.land, onClose: () => Navigator.pop(context)),
      if (m.at > 0) Text(UmrahPeople.joined(m.at), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
      const SizedBox(height: 12),
      SoftCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('درجته', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: soft))),
            Text(umrahNum(m.score), style: const TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(value: (m.score / gate).clamp(0.0, 1.0), minHeight: 8, color: left <= 0 ? kGuestGreen : brownOf(context), backgroundColor: soft.withValues(alpha: 0.18)),
          ),
          const SizedBox(height: 8),
          Text(left <= 0 ? 'دخل السحب، وله ${ar(m.score ~/ gate)} ${m.score ~/ gate == 1 ? 'فرصة' : m.score ~/ gate <= 10 ? 'فرص' : 'فرصة'}' : 'بقي له ${umrahNum(left)} ليدخل السحب', style: TextStyle(fontSize: 13, height: 1.6, fontWeight: FontWeight.w600, color: left <= 0 ? kGuestGreen : soft)),
        ]),
      ),
      _head('من أين جاءت'),
      _card([
        _line('دعوة الناس برابطه', '${ar(m.joins)} انضموا، من ${ar(m.opens)} فتحوا الرابط', umrahNum(m.byLink), dim: m.joins == 0),
        _line('استعماله للتطبيق', run > 0 ? 'أيامه المتتالية الآن: ${ar(run)}' : 'ليست له أيام متتالية الآن', umrahNum(m.own), dim: m.own == 0),
      ]),
      _head('أعماله في التطبيق'),
      _card([
        kind('استعمل التطبيق 5 دقائق', UmrahPts.attend, 'a'),
        kind('استمع إلى قارئ 10 دقائق', UmrahPts.listen, 'l'),
        kind('سمّع نصف صفحة', UmrahPts.recite, 't'),
        kind('سمّع 10 صفحات متتالية', UmrahPts.tenPages, 'q'),
        kind('اختبار الحفظ', UmrahPts.test, 'x'),
        kind('أذكار الصباح والمساء', UmrahPts.adhkar, 'z'),
        _line('سبعة أيام متتالية', '', d('w') == 1 ? '+${umrahNum(UmrahPts.week)}' : 'لم يبلغها', dim: d('w') != 1),
      ]),
      if (m.by.isNotEmpty) ...[
        _head('من دعاه'),
        _card([_line(m.by, '', '')]),
      ],
      if (m.guests.isNotEmpty) ...[
        _head('انضموا عن طريقه', n: ar(math.max(m.joins, m.guests.length))),
        _card([
          for (final g in m.guests)
            InkWell(
              onTap: () {
                Navigator.pop(context);
                if (widget.under.mounted) openEntrant(widget.under, (g.$1, g.$2, g.$4));
              },
              child: _line(g.$1, g.$3 > 0 ? UmrahPeople.joined(g.$3).replaceFirst('سجّل', 'انضم') : '', g.$2, tone: soft),
            ),
        ]),
      ],
      if (use != null) ...[
        const SizedBox(height: 18),
        SoftButton(label: 'قراءته واستماعه وهاتفه', icon: Sf.bar_chart_rounded, soft: true, onTap: () => openReader(context, use)),
      ],
      if (use != null && use.uid.isNotEmpty) ...[
        const SizedBox(height: 10),
        SoftButton(
            label: tr('راسله'),
            icon: Sf.send_rounded,
            onTap: () {
              Navigator.pop(context);
              if (widget.under.mounted) Navigator.of(widget.under).push(MaterialPageRoute(builder: (_) => DmScreen(who: use.uid, name: m.name)));
            }),
      ],
    ]);
  }
}
