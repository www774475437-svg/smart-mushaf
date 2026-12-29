import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;

import '../data/api.dart';
import '../services/prefs.dart';
import '../services/push.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../ui/sf.dart';
import '../widgets/common.dart';
import '../widgets/fatwa.dart';
import 'ask_screen.dart';
import 'fatwa_screen.dart';

const sorts = [('new', 'الأحدث'), ('read', 'الأكثر قراءة'), ('old', 'الأقدم')];

/// فتاوى تتوالى صفحةً بعد صفحة كلما نزل القارئ.
class FatwaFeed extends StatefulWidget {
  final String path;
  final Map<String, String> query;
  final Widget? head;
  final bool sortable;
  final double bottom;
  const FatwaFeed({super.key, this.path = '/fatwas', this.query = const {}, this.head, this.sortable = true, this.bottom = 30});
  @override
  State<FatwaFeed> createState() => _FatwaFeedState();
}

class _FatwaFeedState extends State<FatwaFeed> {
  final List<Json> _l = [];
  int _page = 0, _pages = 1, _total = 0, _gen = 0;
  bool _busy = false, _near = false;
  String? _err;
  String _sort = 'new';
  @override
  void initState() {
    super.initState();
    _more();
  }

  @override
  void didUpdateWidget(FatwaFeed o) {
    super.didUpdateWidget(o);
    if ('${o.query}' != '${widget.query}' || o.path != widget.path) _again();
  }

  Future<void> _again() async {
    _gen++;
    setState(() {
      _l.clear();
      _page = 0;
      _pages = 1;
      _err = null;
      _busy = false;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_busy || _page >= _pages) return;
    _busy = true;
    final g = _gen;
    try {
      final j = await Api.I.open(widget.path, {...widget.query, if (widget.sortable) 'sort': _sort, 'page': '${_page + 1}'});
      if (!mounted || g != _gen) return;
      setState(() {
        _page++;
        _pages = (j['pages'] as num? ?? 1).toInt();
        _total = (j['total'] as num? ?? 0).toInt();
        _near = j['near'] == true;
        final seen = {for (final x in _l) x['id']};
        _l.addAll(rows(j['items']).where((x) => !seen.contains(x['id'])));
        _err = null;
      });
    } catch (e) {
      if (mounted && g == _gen) setState(() => _err = '$e');
    }
    if (g == _gen) _busy = false;
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator.adaptive(
        onRefresh: _again,
        child: ListView.builder(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(top: 6, bottom: MediaQuery.paddingOf(context).bottom + widget.bottom),
          itemCount: _l.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (widget.head != null) widget.head!,
                if (widget.sortable && (_total > 1 || _sort != 'new'))
                  Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: LensTabs(items: [for (final s in sorts) s.$2], selected: sorts.indexWhere((s) => s.$1 == _sort), onChanged: (i) {
                    _sort = sorts[i].$1;
                    _again();
                  })),
                if (_near && _l.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 10), child: Text('لم نجد كل الكلمات معًا، وهذا أقرب ما وجدنا.', style: TextStyle(color: Pal.muted(context)))),
              ]);
            }
            if (i <= _l.length) {
              if (i == _l.length) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _more() : null);
              final f = _l[i - 1];
              return FatwaCard(f, onTap: () => openFatwa(context, f['id'] as int));
            }
            if (_err != null) return EmptyState(icon: CupertinoIcons.wifi_slash, text: _err!, action: SizedBox(width: 190, child: SoftButton(label: 'إعادة المحاولة', soft: true, onTap: _l.isEmpty ? _again : () => setState(() { _err = null; _more(); }))));
            if (_page < _pages) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator.adaptive()));
            return _l.isEmpty ? Padding(padding: const EdgeInsets.only(top: 40), child: EmptyState(icon: CupertinoIcons.doc_text_search, text: widget.path == '/search' ? 'لم نجد شيئًا. جرّب كلمة أخرى، أو اسأل الشيخ.' : 'لا فتاوى هنا بعد.')) : const SizedBox.shrink();
          },
        ),
      );
}

class ListScreen extends StatelessWidget {
  final String title;
  final Map<String, String> query;
  final List<Json> subs;
  final String? note;
  final bool sortable;
  const ListScreen({super.key, required this.title, this.query = const {}, this.subs = const [], this.note, this.sortable = true});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(title), actions: [TopAction(CupertinoIcons.search, tip: 'بحث', onTap: () => pushPage(context, SearchScreen(chapter: query['chapter'] ?? ''))), const SizedBox(width: 10)]),
      body: FatwaFeed(
          query: query,
          sortable: sortable,
          head: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (note != null) Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 12), child: Text(note!, style: TextStyle(color: Pal.muted(context), height: 1.7))),
            if (subs.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in subs) TopPill(icon: CupertinoIcons.folder, label: '${s['name']}${(s['n'] as num? ?? 0) > 0 ? '  ${s['n']}' : ''}', onTap: () => pushPage(context, ListScreen(title: '${s['name']}', query: {'chapter': '${s['id']}'}))),
                  ])),
          ])));
}

class ChaptersTab extends StatelessWidget {
  final ScrollController controller;
  const ChaptersTab({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => SafeArea(
      bottom: false,
      child: Loaded(
          kept: () => Api.I.kept('/chapters'),
          load: () => Api.I.open('/chapters'),
          builder: (context, j, reload) {
            final l = rows(j['items']);
            return RefreshIndicator.adaptive(
                onRefresh: reload,
                child: ListView(controller: controller, physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: EdgeInsets.only(top: 4, bottom: barRoom(context)), children: [
                  const PageHead(title: 'الأبواب'),
                  const SizedBox(height: 6),
                  for (final (i, c) in l.indexed)
                    ListCell(
                        first: i == 0,
                        last: i == l.length - 1,
                        indent: 20,
                        child: InkWell(
                            onTap: () => pushPage(context, ListScreen(title: '${c['name']}', query: {'chapter': '${c['id']}'}, subs: rows(c['subs']), note: '${c['about'] ?? ''}'.isEmpty ? null : '${c['about']}')),
                            child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 14, 20, 14),
                                child: Row(children: [
                                  Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('${c['name']}', style: const TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700)),
                                    if (rows(c['subs']).isNotEmpty) Text(rows(c['subs']).map((s) => s['name']).join('، '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, height: 1.7, color: Pal.muted(context))),
                                  ])),
                                  if ((c['n'] as num) > 0) NumTag(c['n'] as Object),
                                  const SizedBox(width: 8),
                                  Icon(CupertinoIcons.chevron_left, size: 16, color: Pal.muted(context)),
                                ])))),
                ]));
          }));
}

class SheikhTile extends StatelessWidget {
  final Json s;
  const SheikhTile(this.s, {super.key});
  @override
  Widget build(BuildContext context) => SoftCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      onTap: () => pushPage(context, SheikhScreen(id: s['id'] as int)),
      child: Row(children: [
        NameCircle('${s['name']}', size: 52),
        const SizedBox(width: 14),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nameOf(s), style: const TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700, height: 1.5)),
          Text(countF((s['n'] as num).toInt()), style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, color: Pal.muted(context))),
        ])),
        Icon(CupertinoIcons.chevron_left, size: 17, color: Pal.muted(context)),
      ]));
}

class SheikhsTab extends StatelessWidget {
  final ScrollController controller;
  const SheikhsTab({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => SafeArea(
      bottom: false,
      child: Loaded(
          kept: () => Api.I.kept('/sheikhs'),
          load: () => Api.I.open('/sheikhs'),
          builder: (context, j, reload) => RefreshIndicator.adaptive(
              onRefresh: reload,
              child: ListView(controller: controller, physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: EdgeInsets.only(top: 4, bottom: barRoom(context)), children: [
                const PageHead(title: 'المشايخ'),
                const SizedBox(height: 6),
                for (final s in rows(j['items'])) SheikhTile(s),
              ]))));
}

class SheikhScreen extends StatelessWidget {
  final int id;
  final String slug;
  const SheikhScreen({super.key, this.id = 0, this.slug = ''});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(),
      body: Loaded(
          kept: () => Api.I.kept('/sheikhs'),
          load: () => Api.I.open('/sheikhs'),
          builder: (context, j, _) {
            final s = rows(j['items']).where((x) => x['id'] == id || (slug.isNotEmpty && x['slug'] == slug)).firstOrNull;
            if (s == null) return const EmptyState(icon: CupertinoIcons.person_crop_circle, text: 'لم نجد هذه الصفحة');
            final links = [for (final l in s['links'] as List? ?? const []) ('${(l as List)[0]}', '${l[1]}')], bio = '${s['bio'] ?? ''}'.trim(), sid = s['id'] as int;
            return FatwaFeed(
                query: {'sheikh': '$sid'},
                head: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SoftCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                      child: Column(children: [
                        NameCircle('${s['name']}', size: 78),
                        const SizedBox(height: 12),
                        Text(nameOf(s), textAlign: TextAlign.center, style: const TextStyle(fontFamily: kUiFont, fontSize: 21, fontWeight: FontWeight.w700, height: 1.5)),
                        Text(countF((s['n'] as num).toInt()), style: TextStyle(fontFamily: kUiFont, color: Pal.muted(context))),
                        const SizedBox(height: 16),
                        Row(children: [
                          if (s['accepts'] == 1) ...[Expanded(child: SoftButton(label: 'اسأله', icon: CupertinoIcons.chat_bubble_text, onTap: () => pushPage(context, AskScreen(sheikh: sid)))), const SizedBox(width: 10)],
                          Expanded(
                              child: ListenableBuilder(
                                  listenable: Push.I,
                                  builder: (context, _) => SoftButton(soft: true, label: Push.I.following(sid) ? 'متابَع' : 'تابِعه', icon: Push.I.following(sid) ? CupertinoIcons.bell_fill : CupertinoIcons.bell, onTap: () async {
                                        final on = await Push.I.follow(sid);
                                        if (context.mounted) toast(context, on ? 'يصلك تنبيه بكل فتوى جديدة له' : 'توقفت المتابعة');
                                      }))),
                        ]),
                        if (links.isNotEmpty) ...[const SizedBox(height: 14), Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final (t, u) in links) TopPill(icon: CupertinoIcons.link, label: t, onTap: () => openUrl(context, u))])],
                      ])),
                  if (bio.isNotEmpty) SoftCard(margin: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Text('ترجمته', style: TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700)), const SizedBox(height: 8), RichAnswer(bio, size: 19)])),
                ]));
          }));
}

class SearchScreen extends StatefulWidget {
  final String chapter, q;
  const SearchScreen({super.key, this.chapter = '', this.q = ''});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _c = TextEditingController(text: widget.q);
  late String _q = widget.q, _ch = widget.chapter;
  int _sh = 0, _n = 0;
  List<Json> _chapters = [], _sheikhs = [];
  @override
  void initState() {
    super.initState();
    Api.I.open('/chapters').then((j) => mounted ? setState(() => _chapters = rows(j['items'])) : null, onError: (_) {});
    Api.I.open('/sheikhs').then((j) => mounted ? setState(() => _sheikhs = rows(j['items'])) : null, onError: (_) {});
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _typed(String v) {
    setState(() {});
    final n = ++_n;
    Future.delayed(const Duration(milliseconds: 450), () {
      if (!mounted || n != _n) return;
      setState(() => _q = v.trim());
      if (v.trim().length > 2) Prefs.I.searched(v.trim());
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(titleSpacing: 0, title: Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: SearchPill(controller: _c, hint: 'كلمة أو رقم فتوى', onChanged: _typed, autofocus: widget.q.isEmpty))),
        body: Column(children: [
          if (_chapters.isNotEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(children: [
                  Expanded(child: _Filter(_ch.isEmpty ? 'كل الأبواب' : chapterItems(_chapters).firstWhere((e) => e.$1 == _ch, orElse: () => ('', 'كل الأبواب')).$2.replaceFirst('— ', ''), chapterItems(_chapters), _ch, (v) => setState(() => _ch = v))),
                  const SizedBox(width: 8),
                  Expanded(child: _Filter(_sh == 0 ? 'كل المشايخ' : '${_sheikhs.firstWhere((s) => s['id'] == _sh)['name']}', [('0', 'كل المشايخ'), for (final s in _sheikhs) ('${s['id']}', nameOf(s))], '$_sh', (v) => setState(() => _sh = int.parse(v)))),
                ])),
          Expanded(
              child: _q.isEmpty
                  ? ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
                      if (Prefs.I.searches.isNotEmpty) ...[
                        Row(children: [const Expanded(child: Text('بحثت عنه من قبل', style: TextStyle(fontWeight: FontWeight.w700))), TextButton(onPressed: () => setState(Prefs.I.clearSearches), child: const Text('مسح'))]),
                        for (final s in Prefs.I.searches) ListTile(leading: Icon(CupertinoIcons.clock, size: 19, color: Pal.muted(context)), title: Text(s), onTap: () { _c.text = s; setState(() => _q = s); }),
                      ] else
                        const Padding(padding: EdgeInsets.only(top: 60), child: EmptyState(icon: CupertinoIcons.search, text: 'ابحث في الأسئلة والأجوبة، أو اكتب رقم الفتوى لتفتحها.')),
                    ])
                  : FatwaFeed(path: '/search', sortable: false, query: {'q': _q, if (_ch.isNotEmpty) 'chapter': _ch, if (_sh > 0) 'sheikh': '$_sh'})),
        ]),
      );
}

class _Filter extends StatelessWidget {
  final String text, value;
  final List<(String, String)> items;
  final ValueChanged<String> onChanged;
  const _Filter(this.text, this.items, this.value, this.onChanged);
  @override
  Widget build(BuildContext context) => Builder(
      builder: (c) => SoftCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          onTap: () async {
            final r = await showModalBottomSheet<String>(context: context, isScrollControlled: true, useSafeArea: true, builder: (s) => ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(s).height * .75), child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 24), children: [for (final (v, t) in items) ListTile(contentPadding: EdgeInsetsDirectional.only(start: t.startsWith('— ') ? 44 : 24, end: 24), title: Text(t.replaceFirst('— ', '')), trailing: v == value ? Icon(CupertinoIcons.checkmark_alt, color: Pal.accent(context)) : null, onTap: () => Navigator.pop(s, v))])));
            if (r != null) onChanged(r);
          },
          child: Row(children: [Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)), Icon(CupertinoIcons.chevron_down, size: 15, color: Pal.muted(context))])));
}
