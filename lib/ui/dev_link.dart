import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';

import '../services/majlis_store.dart' show kSite;
import '../services/readers.dart';
import '../services/settings.dart';
import '../services/share.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'fresh_line.dart';
import 'page_route.dart';
import 'readers_dev.dart';

/// One who registered in the contest: his name, his land, his mark, when he came by another's link
/// (or registered, where he came by none), and the mark he came by.
class LinkGuest {
  final String id, name, land, mark, by;
  final int at;
  const LinkGuest(this.id, this.name, this.land, this.mark, this.by, this.at);
}

/// Who came by whom, from the papers the contest already keeps (umrah and umrahBy); for the developer alone.
class LinkTree {
  /// Each mark, and those with a name who came by it, the newest first.
  final Map<String, List<LinkGuest>> kids;

  /// Those with a name who came by no one's link, or by one whose name is not known.
  final List<LinkGuest> roots;

  /// Accounts that came by a mark and wrote no name in the contest.
  final Map<String, int> nameless;
  const LinkTree(this.kids, this.roots, this.nameless);

  static LinkTree build(List<(String, Map<String, dynamic>)> people, List<(String, Map<String, dynamic>)> by, String dev) {
    int at(Map<String, dynamic> m) => (m['at'] as num?)?.toInt() ?? 0;
    final via = {for (final b in by) b.$1: b.$2};
    final named = <String>{}, marks = <String>{dev};
    final all = <LinkGuest>[];
    for (final (id, m) in people) {
      final n = '${m['n'] ?? ''}'.trim();
      if (n.isEmpty) continue;
      named.add(id);
      final b = via[id];
      final mark = '${m['r'] ?? ''}'.trim();
      if (mark.isNotEmpty) marks.add(mark);
      all.add(LinkGuest(id, n, '${m['c'] ?? ''}'.trim(), mark, '${b?['r'] ?? ''}'.trim(), b == null ? at(m) : at(b)));
    }
    all.sort((a, b) => b.at.compareTo(a.at));
    final kids = <String, List<LinkGuest>>{};
    final roots = <LinkGuest>[];
    for (final g in all) {
      if (g.by.isNotEmpty && g.by != g.mark && marks.contains(g.by)) {
        (kids[g.by] ??= []).add(g);
      } else {
        roots.add(g);
      }
    }
    final nameless = <String, int>{};
    for (final (id, m) in by) {
      final r = '${m['r'] ?? ''}'.trim();
      if (!named.contains(id) && r.isNotEmpty) nameless[r] = (nameless[r] ?? 0) + 1;
    }
    // those who brought the most stand first
    roots.sort((a, b) => (kids[b.mark]?.length ?? 0).compareTo(kids[a.mark]?.length ?? 0));
    return LinkTree(kids, roots, nameless);
  }
}

/// The developer's own link, outside the contest: the page it opens (tool/site/go.html) counts each
/// press of it, all together and by its hour. This page, in his box alone, shows him the numbers.
class DevLinkScreen extends StatefulWidget {
  /// The link shown: his own one, or one of those he named.
  final String mark;
  const DevLinkScreen({super.key, this.mark = kDevMark});

  /// For the pictures only.
  static (LinkTree, Map<DateTime, int>, int)? peek;
  @override
  State<DevLinkScreen> createState() => _DevLinkScreenState();
}

class _DevLinkScreenState extends State<DevLinkScreen> {
  String get _mark => widget.mark;
  bool get _main => _mark == kDevMark;

  /// The presses, the phones, those who joined, and those of them who came back after the link's hours, for
  /// each of his named links.
  Map<String, (int, int, int, int)> _of = const {};
  static const _days = 14;
  int _tab = 0;
  LinkTree? _tree;
  final _open = <String>{};
  int _people = 0, _joined = 0, _kept = 0, _all = 0, _back = 0;

  /// The presses of the last two weeks: the beginning of the hour (his own time) and how many.
  Map<DateTime, int> _hours = const {};
  bool _loading = true, _failed = false, _old = false;

  /// When the numbers on the page were brought.
  int _at = 0;

  String get _link => '${kSite}go.html?r=$_mark';

  /// A page of this link's two numbers alone (who pressed it, who took the app), for the one it was made for.
  String get _stat => '${kSite}go.html?r=$_mark&n=1';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Those who came back after the hours set for the link; where none are set, all who joined.
  static Future<int> _after(String mark, int joined) async {
    final h = DevLinks.I.hoursOf(mark);
    return h <= 0 ? joined : await DevGuests.after(mark, h);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
  static int _num(Map<String, dynamic>? m, String k) => (m?[k] as num?)?.toInt() ?? 0;

  Future<void> _load() async {
    final k = DevLinkScreen.peek;
    if (k != null) {
      _tree = k.$1;
      _hours = k.$2;
      _tab = k.$3;
      _all = 128;
      _people = 97;
      _joined = 14;
      _kept = 9;
      _of = {for (final (i, e) in DevLinks.I.all.indexed) e.$1: (40 - i * 13, 31 - i * 11, 6 - i * 2, 4 - i * 2)};
      _at = DateTime.now().millisecondsSinceEpoch;
      _loading = false;
      return;
    }
    final began = DateTime.now().millisecondsSinceEpoch;
    try {
      final refs = FirebaseFirestore.instance.collection('refs');
      final from = DateTime.now().toUtc().subtract(const Duration(days: _days));
      final head = '$_mark-${from.year}${_two(from.month)}${_two(from.day)}00';
      const fresh = GetOptions(source: Source.server);
      final a = (await refs.doc(_mark).get(fresh)).data();
      final b = (await refs.doc('$_mark-all').get(fresh)).data();
      final q = await refs.where(FieldPath.documentId, isGreaterThanOrEqualTo: head).where(FieldPath.documentId, isLessThan: '$_mark-:').get(fresh);
      final h = <DateTime, int>{};
      for (final d in q.docs) {
        final t = d.id.substring(_mark.length + 1);
        if (t.length != 10 || int.tryParse(t) == null) continue;
        var at = DateTime.utc(int.parse(t.substring(0, 4)), int.parse(t.substring(4, 6)), int.parse(t.substring(6, 8)), int.parse(t.substring(8))).toLocal();
        // a phone whose clock runs ahead wrote an hour that has not come: it is of this hour
        final now = DateTime.now();
        if (at.isAfter(now)) at = DateTime(now.year, now.month, now.day, now.hour);
        h[at] = (h[at] ?? 0) + _num(d.data(), 'o');
      }
      final db = FirebaseFirestore.instance;
      final us = await db.collection('umrah').get(fresh), bs = await db.collection('umrahBy').get(fresh);
      final tree = LinkTree.build([for (final d in us.docs) (d.id, d.data())], [for (final d in bs.docs) (d.id, d.data())], _mark);
      final of = <String, (int, int, int, int)>{};
      await DevLinks.I.load();
      final kept = await _after(_mark, _num(a, 'j'));
      if (_main) {
        await Future.wait([
          for (final e in DevLinks.I.all)
            () async {
              final x = (await refs.doc(e.$1).get(fresh)).data(), y = (await refs.doc('${e.$1}-all').get(fresh)).data();
              of[e.$1] = (_num(y, 'o'), _num(x, 'o'), _num(x, 'j'), await _after(e.$1, _num(x, 'j')));
            }(),
        ]);
      }
      if (!mounted) return;
      setState(() {
        _of = of;
        _tree = tree;
        _people = _num(a, 'o');
        _joined = _num(a, 'j');
        _kept = kept;
        _all = _num(b, 'o');
        _hours = h;
        _at = began;
        _loading = _failed = _old = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // those brought before stay, with their hour
        _old = _at > 0;
        _failed = !_old;
      });
      // said once the page stands, however soon it failed
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, tr('تعذّر إحضار العدد. تأكد من اتصال الشبكة.'));
      });
    }
  }

  String _hour(DateTime t) => '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${_two(t.minute)} ${tr(t.hour < 12 ? 'ص' : 'م')}';

  String _when(int ms) {
    if (ms <= 0) return '';
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final n = DateTime.now();
    final days = DateTime(n.year, n.month, n.day).difference(DateTime(t.year, t.month, t.day)).inHours;
    return '${days <= 1 ? tr('اليوم') : (days <= 25 ? tr('أمس') : '${t.year}/${t.month}/${t.day}')} ${_hour(t)}';
  }

  /// One person, and under him those who came by his link when his row is touched.
  List<Widget> _person(BuildContext context, LinkGuest g, int depth, Set<String> above) {
    final kids = above.contains(g.mark) ? const <LinkGuest>[] : (_tree?.kids[g.mark] ?? const <LinkGuest>[]);
    final more = above.contains(g.mark) ? 0 : (_tree?.nameless[g.mark] ?? 0);
    final n = kids.length + more;
    final open = _open.contains(g.id);
    final brown = brownOf(context), soft = softInk(context);
    return [
      InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: n == 0 ? null : () => setState(() => open ? _open.remove(g.id) : _open.add(g.id)),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(10.0 + (depth > 5 ? 5 : depth) * 20, 8, 10, 8),
          child: Row(children: [
            if (depth > 0) Container(width: 3, height: 34, margin: const EdgeInsetsDirectional.only(end: 10), decoration: BoxDecoration(color: brown.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(2))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: isDevMark(g.by) ? kGuestGreen : null)),
                Text([if (g.by != _mark) DevLinks.I.nameOf(g.by), g.land, _when(g.at)].where((x) => x.isNotEmpty).join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft)),
              ]),
            ),
            if (n > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: brown.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Text('${tr('جاء به')} ${ar(n)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)),
              ),
              const SizedBox(width: 4),
              Icon(open ? Sf.keyboard_arrow_up_rounded : Sf.keyboard_arrow_down_rounded, size: 20, color: soft),
            ],
          ]),
        ),
      ),
      if (open) ...[
        for (final k in kids) ..._person(context, k, depth + 1, {...above, g.mark}),
        if (more > 0) _rest(context, more, depth + 1),
      ],
    ];
  }

  Widget _rest(BuildContext context, int n, int depth) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(10.0 + (depth > 5 ? 5 : depth) * 20, 6, 10, 8),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text('${tr('بلا اسم في المسابقة')}: ${ar(n)}', style: TextStyle(fontSize: 12.5, color: softInk(context)))),
      );

  List<Widget> _names(BuildContext context) {
    final t = _tree;
    final soft = softInk(context);
    Widget none(String x) => Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child: Text(tr(x), textAlign: TextAlign.center, style: TextStyle(color: soft))));
    if (t == null) return [none(_loading ? 'جارٍ التحميل…' : 'تعذّر إحضار العدد. تأكد من اتصال الشبكة.')];
    final mine = t.kids[_mark] ?? const <LinkGuest>[];
    final more = t.nameless[_mark] ?? 0;
    Widget card(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 4), child: Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: brownOf(context)))),
              ...rows,
            ]),
          ),
        );
    return [
      card('${tr(_main ? 'جاؤوا برابطك أنت' : 'جاؤوا بهذا الرابط')} (${ar(mine.length + more)})', [
        if (mine.isEmpty && more == 0) none('لم يسجّل أحد برابطك بعد.'),
        for (final g in mine) ..._person(context, g, 0, {_mark}),
        if (more > 0) _rest(context, more, 0),
      ]),
      if (_main) card('${tr('بقية المسجّلين')} (${ar(t.roots.length)})', [
        if (t.roots.isEmpty) none('لم يسجّل أحد بعد.'),
        for (final g in t.roots) ..._person(context, g, 0, const {}),
      ]),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(tr('المس الاسم الذي بجانبه «جاء به» ليظهر تحته من جاء برابطه، ومن جاء برابط كل واحد منهم. ولا يُعرف إلا من دخل بحسابه؛ لذلك قد يكون عدد المنضمّين أكبر من الأسماء.'), style: TextStyle(fontSize: 12, color: soft, height: 1.7)),
      ),
    ];
  }

  static String _n(int n) => n < 0 ? '-' : ar(n);

  /// The second number of a link: of those very ones who joined, how many came back after the hours set for it.
  Widget _back2(BuildContext context) {
    final h = DevLinks.I.hoursOf(_mark);
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      onTap: _loading || _failed ? null : _setHours,
      child: Row(children: [
        const Icon(Sf.schedule_rounded, color: kGuestGreen, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(h <= 0 ? tr('عادوا بعد مدة') : '${tr('عادوا بعد')} ${linkSpan(h)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(tr(h <= 0 ? 'المس هنا لتحدد المدة: ساعات أو أيام.' : 'من الذين انضموا أنفسهم. المس هنا لتغيّر المدة.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: softInk(context))),
          ]),
        ),
        const SizedBox(width: 10),
        if (h > 0) Text(_loading ? ' ' : (_failed ? '-' : _n(_kept)), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2, color: kGuestGreen)),
        const SizedBox(width: 4),
        Icon(Sf.chevron_left_rounded, size: 18, color: softInk(context)),
      ]),
    );
  }

  Widget _box(IconData icon, int n, String label, {VoidCallback? onTap}) => Expanded(
        child: SoftCard(
          radius: 22,
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
          child: Column(children: [
            Icon(icon, color: onTap == null ? brownOf(context) : kGuestGreen, size: 22),
            const SizedBox(height: 6),
            Text(_loading ? ' ' : (_failed ? '-' : ar(n)), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2, color: onTap == null ? null : kGuestGreen)),
            const SizedBox(height: 2),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(child: Text(tr(label), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: onTap == null ? softInk(context) : kGuestGreen, fontWeight: FontWeight.w600))),
              if (onTap != null) const Icon(Sf.chevron_left_rounded, size: 15, color: kGuestGreen),
            ]),
          ]),
        ),
      );

  /// Asks for the name of a link: another name for this one.
  Future<String?> _ask(String title, String now) async => (await showDialog<(String, int)>(context: context, builder: (_) => _LinkAsk(title: title, name: now)))?.$1;

  void _openLink(String mark) {
    final was = DevLinks.I.hoursOf(mark);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DevLinkScreen(mark: mark))).then((_) async {
      if (!mounted) return;
      setState(() {});
      // its hours were changed on its own page: its second number here follows
      final o = _of[mark];
      if (o == null || was == DevLinks.I.hoursOf(mark) || DevLinkScreen.peek != null) return;
      final k = await _after(mark, o.$3);
      if (mounted) setState(() => _of = {..._of, mark: (o.$1, o.$2, o.$3, k)});
    });
  }

  Future<void> _add() async {
    final v = await showDialog<(String, int)>(context: context, builder: (_) => const _LinkAsk(title: 'رابط جديد', name: '', hours: 0));
    if (v == null) return;
    final m = await DevLinks.I.save(v.$1, after: v.$2);
    if (!mounted) return;
    if (m == null) return toast(context, tr('تعذّر الحفظ. تأكد من اتصال الشبكة.'));
    setState(() => _of = {..._of, m: (0, 0, 0, 0)});
    _openLink(m);
  }

  Future<void> _rename() async {
    final n = await _ask('اسم الرابط', DevLinks.I.nameOf(_mark));
    if (n == null) return;
    final m = await DevLinks.I.save(n, mark: _mark);
    if (!mounted) return;
    if (m == null) return toast(context, tr('تعذّر الحفظ. تأكد من اتصال الشبكة.'));
    setState(() {});
  }

  /// The hours of this link are changed, whenever he likes; the second number is counted again by them at once.
  Future<void> _setHours() async {
    final v = await showDialog<(String, int)>(context: context, builder: (_) => _LinkAsk(title: 'مدة البقاء', hours: DevLinks.I.hoursOf(_mark)));
    if (v == null) return;
    final m = await DevLinks.I.save(_main ? 'رابط المطوّر' : DevLinks.I.nameOf(_mark), mark: _mark, after: v.$2);
    if (!mounted) return;
    if (m == null) return toast(context, tr('تعذّر الحفظ. تأكد من اتصال الشبكة.'));
    final k = await _after(_mark, _joined);
    if (mounted) setState(() => _kept = k);
  }

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text(tr('حذف الرابط من قائمتك؟')),
        content: Text(tr('يبقى الرابط يعمل عند من وصله، لكن لا تعود ترى اسمه ولا أرقامه هنا.'), textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('احذف'))),
        ],
      ),
    );
    if (ok != true) return;
    final done = await DevLinks.I.remove(_mark);
    if (!mounted) return;
    done ? Navigator.of(context).pop() : toast(context, tr('تعذّر الحذف. تأكد من اتصال الشبكة.'));
  }

  /// His named links, each with its three numbers; a touch opens the same page for it.
  Widget _links(BuildContext context) {
    final soft = softInk(context), brown = brownOf(context);
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 4, 0),
          child: Row(children: [
            Expanded(child: Text(tr('روابط بأسماء'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: brown))),
            TextButton.icon(onPressed: _loading ? null : _add, icon: const Icon(Sf.add_rounded, size: 18), label: Text(tr('أضف رابطًا'), style: const TextStyle(fontWeight: FontWeight.w800))),
          ]),
        ),
        if (DevLinks.I.all.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
            child: Text(tr('اجعل لكل مجموعة أو قناة رابطًا باسمها، فتعرف كم ضغطه أهلها ومن انضم منهم.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
          ),
        for (final e in DevLinks.I.all)
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _openLink(e.$1),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                    if (DevLinks.I.hoursOf(e.$1) > 0)
                      Text('${tr('عادوا بعد')} ${linkSpan(DevLinks.I.hoursOf(e.$1))}: ${_n(_of[e.$1]?.$4 ?? 0)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, height: 1.7, fontWeight: FontWeight.w700, color: kGuestGreen)),
                    Text('${ar(_of[e.$1]?.$1 ?? 0)} ${tr('ضغطة')} • ${ar(_of[e.$1]?.$2 ?? 0)} ${tr('فتحوه')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft)),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: kGuestGreen.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                  child: Text('${tr('انضموا')} ${ar(_of[e.$1]?.$3 ?? 0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kGuestGreen)),
                ),
                const SizedBox(width: 4),
                Icon(Sf.chevron_left_rounded, size: 18, color: soft),
              ]),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context), soft = softInk(context);
    final n = DateTime.now();
    final day = DateTime(n.year, n.month, n.day - _back);
    final rows = [
      for (final e in _hours.entries)
        if (e.key.year == day.year && e.key.month == day.month && e.key.day == day.day) e
    ]..sort((x, y) => y.key.compareTo(x.key));
    final sum = rows.fold(0, (s, e) => s + e.value);
    final top = rows.fold(1, (s, e) => e.value > s ? e.value : s);
    final name = _back == 0 ? tr('اليوم') : (_back == 1 ? tr('أمس') : '${day.year}/${day.month}/${day.day}');
    return Scaffold(
      appBar: GlassAppBar(
          title: Text(_main ? tr('رابط المطوّر') : DevLinks.I.nameOf(_mark), maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: _main
              ? null
              : [
                  IconButton(tooltip: tr('تغيير الاسم'), icon: const Icon(Sf.edit_rounded), onPressed: _rename),
                  IconButton(tooltip: tr('حذف'), icon: const Icon(Sf.delete_outline_rounded), onPressed: _remove),
                ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
          Row(children: [
            _box(Sf.touch_app_rounded, _all, 'ضغطة'),
            const SizedBox(width: 10),
            _box(Sf.groups_rounded, _people, 'فتحوه'),
            const SizedBox(width: 10),
            _box(Sf.group_add_rounded, _joined, 'انضموا', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DevGuestsScreen(joined: _joined, mark: _mark)))),
          ]),
          const SizedBox(height: 10),
          _back2(context),
          if (_at > 0) FreshLine(_at, part: _old, padding: const EdgeInsets.fromLTRB(6, 10, 6, 0)),
          const SizedBox(height: 14),
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
            child: Row(children: [
              Expanded(child: Text(_link, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 13))),
              IconButton(
                tooltip: tr('نسخ'),
                icon: const Icon(Sf.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _link));
                  if (context.mounted) toast(context, tr('تم النسخ'));
                },
              ),
              IconButton(tooltip: tr('مشاركة'), icon: const Icon(Sf.ios_share_rounded), onPressed: () => Share.share(_link)),
            ]),
          ),
          const SizedBox(height: 10),
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('رابط الأرقام'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(tr('ترسله لصاحب هذا الرابط، فيرى عدد من ضغطوه ومن نزّلوا التطبيق، لا غير'), style: TextStyle(fontSize: 12, height: 1.6, color: softInk(context))),
                ]),
              ),
              IconButton(
                tooltip: tr('نسخ'),
                icon: const Icon(Sf.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _stat));
                  if (context.mounted) toast(context, tr('تم النسخ'));
                },
              ),
              IconButton(tooltip: tr('مشاركة'), icon: const Icon(Sf.ios_share_rounded), onPressed: () => Share.share(_stat)),
            ]),
          ),
          const SizedBox(height: 14),
          if (_main) ...[_links(context), const SizedBox(height: 14)],
          Seg<int>(values: const [0, 1], selected: _tab, label: (i) => const ['الضغطات', 'من جاء بمن'][i], onChanged: (i) => setState(() => _tab = i)),
          const SizedBox(height: 14),
          if (_tab == 1) ..._names(context),
          if (_tab == 0) ...[
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
            child: Column(children: [
              Row(children: [
                IconButton(tooltip: tr('اليوم السابق'), icon: const Icon(Sf.chevron_left_rounded), onPressed: _back >= _days - 1 ? null : () => setState(() => _back++)),
                Expanded(
                  child: Column(children: [
                    Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text('${ar(sum)} ${tr('ضغطة')}', style: TextStyle(fontSize: 12.5, color: soft)),
                  ]),
                ),
                IconButton(tooltip: tr('اليوم التالي'), icon: const Icon(Sf.chevron_right_rounded), onPressed: _back == 0 ? null : () => setState(() => _back--)),
              ]),
              if (rows.isEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Text(tr(_loading ? 'جارٍ التحميل…' : (_failed ? 'تعذّر إحضار العدد. تأكد من اتصال الشبكة.' : 'لم يضغطه أحد في هذا اليوم.')), style: TextStyle(color: soft))),
              for (final e in rows)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                  child: Row(children: [
                    SizedBox(width: 78, child: Text(_hour(e.key), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(value: e.value / top, minHeight: 9, color: brown, backgroundColor: brown.withValues(alpha: 0.12)),
                      ),
                    ),
                    SizedBox(width: 48, child: Text(ar(e.value), textAlign: TextAlign.end, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                  ]),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Text(tr('كل سطر ساعة كاملة تبدأ من الوقت المكتوب، بتوقيت هاتفك. اسحب إلى أسفل لتحديث الأعداد.'), style: TextStyle(fontSize: 12, color: soft, height: 1.7)),
          ),
          ],
        ]),
      ),
    );
  }
}

/// Those who joined by the developer's own link: each by his name, or by the number that stands for him
/// in «القرّاء», with what he read and his days. For the developer alone.
class DevGuestsScreen extends StatefulWidget {
  final int joined;
  final String mark;
  const DevGuestsScreen({super.key, required this.joined, this.mark = kDevMark});
  @override
  State<DevGuestsScreen> createState() => _DevGuestsScreenState();
}

class _DevGuestsScreenState extends State<DevGuestsScreen> {
  List<ReaderUse>? _l;
  bool _bad = false;

  /// 0 all who joined, 1 those of them who came back after the hours of the link.
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await DevGuests.I.list(widget.mark);
      if (mounted) {
        setState(() {
          _l = l;
          _bad = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final h = DevLinks.I.hoursOf(widget.mark);
    final all = _l;
    final kept = h > 0 && _tab == 1;
    final l = kept ? all?.where((r) => r.back >= h).toList() : all;
    final rest = kept || l == null ? 0 : widget.joined - l.length;
    Widget say(String t) => Padding(padding: const EdgeInsets.fromLTRB(8, 14, 8, 0), child: Text(t, style: TextStyle(fontSize: 12.5, height: 1.8, color: soft)));
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('انضموا من رابطك'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
          if (h > 0) ...[
            Seg<int>(values: const [0, 1], selected: _tab, label: (i) => i == 0 ? tr('انضموا') : '${tr('عادوا بعد')} ${linkSpan(h)}', onChanged: (i) => setState(() => _tab = i)),
            const SizedBox(height: 14),
          ],
          if (l == null)
            Padding(padding: const EdgeInsets.all(50), child: Center(child: _bad ? Text(tr('تعذّر إحضار العدد. تأكد من اتصال الشبكة.'), textAlign: TextAlign.center, style: TextStyle(color: soft)) : const CircularProgressIndicator())),
          if (l != null && l.isNotEmpty)
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Column(children: [
                  for (final (i, r) in l.indexed) ...[
                    if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07)),
                    ReaderRow(r),
                  ],
                ]),
              ),
            ),
          if (l != null && l.isEmpty && rest <= 0) Padding(padding: const EdgeInsets.all(40), child: Text(tr(kept ? 'لم يعد أحد منهم بعد هذه المدة إلى الآن.' : 'لم ينضم أحد برابطك بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft))),
          if (rest > 0) say('${tr('انضموا ولم يُعرف رقمهم بعد')}: ${ar(rest)}. ${tr('يظهر الواحد منهم هنا حين يدخل بحسابه، أو حين يحدّث التطبيق إلى نسخة فيها هذه الميزة.')}'),
          if (l != null && l.isNotEmpty) say(tr('المس أي واحد منهم لترى أيامه الأربعة عشر وكل أرقامه. واللون الأخضر لا يراه أحد غيرك.')),
        ]),
      ),
    );
  }
}

/// A length of time in words: whole days as days, anything else in hours.
String linkSpan(int h) {
  if (h % 24 == 0) {
    final d = h ~/ 24;
    if (d == 1) return tr('يوم');
    if (d == 2) return tr('يومين');
    return '${ar(d)} ${tr(d <= 10 ? 'أيام' : 'يومًا')}';
  }
  if (h == 1) return tr('ساعة');
  if (h == 2) return tr('ساعتين');
  return '${ar(h)} ${tr(h % 100 >= 3 && h % 100 <= 10 ? 'ساعات' : 'ساعة')}';
}

/// The small window of a link: its name, its hours, or both together when it is made. It gives back the two.
class _LinkAsk extends StatefulWidget {
  final String title;
  final String? name;
  final int? hours;
  const _LinkAsk({required this.title, this.name, this.hours});
  @override
  State<_LinkAsk> createState() => _LinkAskState();
}

class _LinkAskState extends State<_LinkAsk> {
  static const _ready = [0, 6, 24, 48, 72, 168];
  late final _name = TextEditingController(text: widget.name ?? '');
  late int _h = widget.hours ?? 0;
  late bool _own = !_ready.contains(_h);
  late final _num = TextEditingController(text: _own ? '$_h' : '');

  @override
  void dispose() {
    _name.dispose();
    _num.dispose();
    super.dispose();
  }

  void _done() {
    var h = _h;
    if (_own) {
      // digits of an Arabic keyboard are taken too
      final t = _num.text.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}');
      final v = int.tryParse(t) ?? 0;
      if (v < 1 || v > kLinkHoursMax) return toast(context, '${tr('اكتب عدد الساعات من 1 إلى')} ${ar(kLinkHoursMax)}');
      h = v;
    }
    final n = _name.text.trim();
    if (widget.name != null && n.isEmpty) return;
    Navigator.pop(context, (n, h));
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context), soft = softInk(context);
    Widget pill(String t, bool on, VoidCallback tap) => InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: on ? brown : brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
            child: Text(t, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: on ? (isDark(context) ? const Color(0xFF1F1B14) : Colors.white) : brown)),
          ),
        );
    return GlassDialog(
      title: Text(tr(widget.title)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.name != null)
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 40,
              decoration: InputDecoration(labelText: tr('اسم الرابط'), hintText: tr('مثل: مجموعة الهدى'), counterText: ''),
              onSubmitted: (_) => widget.hours == null ? _done() : FocusScope.of(context).unfocus(),
            ),
          if (widget.name != null && widget.hours != null) const SizedBox(height: 18),
          if (widget.hours != null) ...[
            Text(tr('كم منهم عاد إلى التطبيق بعد:'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final h in _ready) pill(h == 0 ? tr('بلا مدة') : linkSpan(h), !_own && _h == h, () => setState(() {
                    _own = false;
                    _h = h;
                  })),
              pill(tr('مدة أخرى'), _own, () => setState(() => _own = true)),
            ]),
            if (_own) ...[
              const SizedBox(height: 12),
              TextField(controller: _num, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: tr('عدد الساعات'), counterText: ''), onSubmitted: (_) => _done()),
            ],
            const SizedBox(height: 10),
            Text(tr('عدد الذين انضموا يبقى كما هو. وتستطيع تغيير المدة في أي وقت.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: _done, child: Text(tr('احفظ'))),
      ],
    );
  }
}
