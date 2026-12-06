import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/kutub.dart';
import '../data/quran.dart' show normalizeAr;
import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import '../services/use_time.dart';
import 'arena.dart';
import 'durar_forum.dart';
import 'durar_more.dart';
import 'kutub.dart';
import 'reader.dart' show MushafScreen;

// «درر»: what the readers quote from the books, one under another, each with its source.
// The row under a quote: copy, repost, like, views, save.

Color _bg(BuildContext c) => isDark(c) ? const Color(0xFF060608) : Colors.white;
Color _ink(BuildContext c) => isDark(c) ? const Color(0xFFEDE7DA) : const Color(0xFF14110C);
Color _line(BuildContext c) => isDark(c) ? Colors.white.withValues(alpha: 0.09) : Colors.black.withValues(alpha: 0.08);

/// The name a sheikh is known by, short enough for a line.
String shortAuthor(String a) {
  const known = <String, String>{
    'البخاري': 'الإمام البخاري',
    'مسلم بن الحجاج': 'الإمام مسلم',
    'النووي': 'الإمام النووي',
    'القاسم بن سلا': 'أبو عبيد القاسم بن سلام',
    'الآجُرِّي': 'الآجري',
    'الآجري': 'الآجري',
    'الجمزوري': 'الجمزوري',
    'ابن الجزري': 'ابن الجزري',
    'السعدي': 'السعدي',
    'ابن كثير': 'ابن كثير',
    'الطبري': 'الطبري',
    'البغوي': 'البغوي',
    'القرطبي': 'القرطبي',
    'الوادعي': 'مقبل الوادعي',
    'العثيمين': 'ابن عثيمين',
  };
  final plain = a.replaceAll(RegExp('[\u064b-\u0652\u0670]'), '');
  for (final e in known.entries) {
    if (a.contains(e.key) || plain.contains(e.key)) return e.value;
  }
  return a.split('(').first.trim();
}

String _ago(int ms) {
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes < 1) return 'الآن';
  if (d.inMinutes < 60) return '${ar(d.inMinutes)} د';
  if (d.inHours < 24) return '${ar(d.inHours)} س';
  if (d.inDays < 30) return '${ar(d.inDays)} ي';
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${ar(t.day)}/${ar(t.month)}/${ar(t.year)}';
}

/// The round picture of a person: the first letter of his name until he has a picture.
class DurarAvatar extends StatelessWidget {
  final String name;
  final double size;
  const DurarAvatar(this.name, {super.key, this.size = 42});

  static const _tones = [Color(0xFF0F5C4A), Color(0xFF8A5E24), Color(0xFF3F5873), Color(0xFF7A4B4B), Color(0xFF55603A)];

  @override
  Widget build(BuildContext context) {
    final n = name.trim().isEmpty ? 'ق' : name.trim();
    final tone = _tones[n.codeUnits.fold<int>(0, (a, b) => a + b) % _tones.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
      child: Text(n.characters.first, style: TextStyle(color: Colors.white, fontSize: size * 0.46, fontWeight: FontWeight.w700, height: 1.1)),
    );
  }
}

/// Opens the page of the book a quote was taken from, downloading the book when it is not on the phone.
Future<void> openDurraSource(BuildContext context, Durra d) async {
  // a quote from a tafsir leads to its ayah in the mushaf
  if (d.g >= 0) {
    MushafScreen.open(context, d.page.clamp(1, 604), flashG: d.g);
    return;
  }
  final k = Kutub.I;
  var b = await k.open(d.book);
  if (b == null) {
    if (k.list.isEmpty) await k.load();
    final info = k.info(d.book);
    if (!context.mounted) return;
    if (info == null) {
      toast(context, 'تعذّر فتح الكتاب. تأكد من الاتصال.');
      return;
    }
    toast(context, 'يُحمَّل الكتاب…');
    final ok = await k.download(info);
    if (!context.mounted) return;
    if (!ok) {
      toast(context, 'تعذّر التحميل. تأكد من الاتصال ثم أعد المحاولة');
      return;
    }
    b = await k.open(d.book);
  }
  if (b == null || !context.mounted) return;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: d.book, book: b!, start: d.page)));
}

/// One quote in the list.
class DurraRow extends StatelessWidget {
  final Durra d;
  const DurraRow(this.d, {super.key});

  void _person(BuildContext c) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: d.by)));

  Future<void> _more(BuildContext c) async {
    final v = await showModalBottomSheet<String>(
      context: c,
      backgroundColor: _bg(c),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.chrome_reader_mode_outlined), title: Text(tr(d.g >= 0 ? 'افتح الآية في المصحف' : 'افتح الصفحة في الكتاب')), onTap: () => Navigator.pop(ctx, 'src')),
          ListTile(leading: const Icon(Icons.create_new_folder_outlined), title: Text(tr('أضفها إلى مجموعة')), onTap: () => Navigator.pop(ctx, 'col')),
          if (Cloud.I.isDev && !d.sample) ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: Text(tr('إجراءات المطوّر')), onTap: () => Navigator.pop(ctx, 'dev')),
          if (d.mine || d.sample) ListTile(leading: const Icon(Icons.delete_outline_rounded), title: Text(tr('احذف الدرّة')), onTap: () => Navigator.pop(ctx, 'del')),
        ]),
      ),
    );
    if (!c.mounted) return;
    if (v == 'src') openDurraSource(c, d);
    if (v == 'del') DurarStore.I.remove(d);
    if (v == 'col') addToCollection(c, d);
    if (v == 'dev') devDurraMenu(c, d);
  }

  @override
  Widget build(BuildContext context) {
    final s = DurarStore.I;
    s.seen(d);
    final soft = softInk(context);
    final ink = _ink(context);

    Widget act(IconData icon, String tip, VoidCallback f, {Color? on, String? n}) => Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Tooltip(
              message: tr(tip),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  HapticFeedback.selectionClick();
                  f();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 19, color: on ?? soft),
                    if (n != null) ...[
                      const SizedBox(width: 4),
                      Text(n, style: TextStyle(fontSize: 12.5, color: on ?? soft)),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        );

    final answer = d.qw.isNotEmpty;
    return Container(
      // an answer to the question of the week: a calm graded tint, a little apart from the rest
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _line(context))),
        gradient: answer
            ? LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [
                const Color(0xFF3F5873).withValues(alpha: isDark(context) ? 0.20 : 0.08),
                const Color(0xFF2E8B63).withValues(alpha: isDark(context) ? 0.10 : 0.04),
              ])
            : null,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(customBorder: const CircleBorder(), onTap: () => _person(context), child: DurarAvatar(d.by)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: InkWell(
                  onTap: () => _person(context),
                  child: Text(d.by, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
                ),
              ),
              Text('  ·  ${_ago(d.at)}', style: TextStyle(fontSize: 12.5, color: soft)),
              if (d.sample)
                Container(
                  margin: const EdgeInsetsDirectional.only(start: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(border: Border.all(color: _line(context)), borderRadius: BorderRadius.circular(5)),
                  child: Text(tr('مثال'), style: TextStyle(fontSize: 10.5, color: soft)),
                ),
              const Spacer(),
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _more(context),
                child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.more_horiz_rounded, size: 19, color: soft)),
              ),
            ]),
            if (d.reposted)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Row(children: [
                  Icon(Icons.repeat_rounded, size: 13, color: soft),
                  const SizedBox(width: 4),
                  Text(tr('أعدتَ نشرها'), style: TextStyle(fontSize: 11.5, color: soft)),
                ]),
              ),
            if (answer)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(tr('جواب سؤال الأسبوع'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF3F5873))),
              ),
            const SizedBox(height: 4),
            if (d.ayah.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('﴿${d.ayah}﴾', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 21, height: 1.9, color: brownOf(context))),
              ),
            Text(Cloud.I.textOf(d), textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Scheherazade', fontSize: 20, height: 1.85, color: ink)),
            if (Cloud.I.isEdited(d)) Text(tr('صحّحها المطوّر'), style: TextStyle(fontSize: 11, color: soft)),
            if (Cloud.I.isDev && Cloud.I.isHidden(d)) Text(tr('مخفية عن الناس'), style: const TextStyle(fontSize: 11, color: Color(0xFFB3463F), fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            // the source: a tap opens the very page
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => openDurraSource(context, d),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(border: Border.all(color: _line(context)), borderRadius: BorderRadius.circular(8)),
                child: Row(children: [
                  Icon(d.g >= 0 ? Icons.auto_stories_outlined : Icons.menu_book_outlined, size: 17, color: brownOf(context)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: ink)),
                      Text('${shortAuthor(d.author)}${d.cite.isEmpty ? '' : '  ·  ${arText(d.cite)}'}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: soft)),
                    ]),
                  ),
                  FwdIcon(size: 18, color: soft),
                ]),
              ),
            ),
            const SizedBox(height: 2),
            Row(children: [
              act(Icons.copy_rounded, 'نسخ', () {
                Clipboard.setData(ClipboardData(text: d.copyText));
                toast(context, 'نُسخت الدرّة مع مصدرها');
              }),
              act(Icons.repeat_rounded, 'إعادة نشر', () => s.repost(d), on: d.reposted ? const Color(0xFF1E8A5A) : null, n: d.reposts > 0 ? ar(d.reposts) : null),
              act(d.liked ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined, 'إعجاب', () => s.like(d),
                  on: d.liked ? const Color(0xFF1565C0) : null, n: d.likes > 0 ? ar(d.likes) : (d.liked ? ar(1) : null)),
              act(Icons.bar_chart_rounded, 'المشاهدات', () {}, n: ar(d.views)),
              act(d.saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, 'حفظ', () => s.save(d), on: d.saved ? kGoldDeep : null),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// The word «درر» written large and faint behind the page.
class _Backdrop extends StatelessWidget {
  const _Backdrop();
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Center(
          child: Text('دُرَر',
              style: TextStyle(
                  fontFamily: 'Ruqaa',
                  fontSize: 170,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: brownOf(context).withValues(alpha: isDark(context) ? 0.06 : 0.045))),
        ),
      );
}

class _Empty extends StatelessWidget {
  final String text;
  final bool toBooks;
  const _Empty(this.text, {this.toBooks = false});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(34),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr(text), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.9, color: softInk(context))),
            if (toBooks) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KutubScreen())),
                icon: const Icon(Icons.menu_book_outlined, size: 19),
                label: Text(tr('افتح كتب أهل العلم')),
              ),
            ],
          ]),
        ),
      );
}

class DurarScreen extends StatefulWidget {
  const DurarScreen({super.key});
  @override
  State<DurarScreen> createState() => _DurarScreenState();
}

class _DurarScreenState extends State<DurarScreen> {
  int tab = 0;
  bool searching = false;
  String q = '';
  final _qc = TextEditingController();

  DurarStore get s => DurarStore.I;

  @override
  void initState() {
    super.initState();
    s.load();
    Kutub.I.load();
    // the account, and what the others published
    Cloud.I.init().then((_) {
      Cloud.I.sync();
      Cloud.I.inboxLoad();
    });
  }

  @override
  void dispose() {
    _qc.dispose();
    Cloud.I.flushViews();
    super.dispose();
  }

  List<String> get _sheikhs {
    final out = <String>[];
    for (final b in Kutub.I.list) {
      final a = shortAuthor(b.author);
      if (a.isNotEmpty && !out.contains(a)) out.add(a);
    }
    for (final d in s.all) {
      final a = shortAuthor(d.author);
      if (a.isNotEmpty && !out.contains(a)) out.add(a);
    }
    return out;
  }

  void _openSheikh(String a) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarSheikhScreen(name: a)));

  List<Durra> _filtered() {
    Iterable<Durra> l = s.all;
    if (!Cloud.I.isDev) l = l.where((d) => !Cloud.I.isHidden(d));
    if (tab == 1) l = l.where((d) => s.follows_(d.by));
    if (q.isNotEmpty) {
      final n = normalizeAr(q);
      l = l.where((d) => normalizeAr('${d.ayah} ${d.text} ${d.title} ${d.author} ${d.by}').contains(n));
    }
    return l.toList();
  }

  /// The sheikhs he pinned, at the top towards the left.
  Widget _favs(BuildContext context) {
    final brown = brownOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _line(context)))),
      alignment: AlignmentDirectional.centerEnd,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(children: [
          for (final a in s.fav)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () => _openSheikh(a),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    border: Border.all(color: brown.withValues(alpha: 0.45)),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(a, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink(context))),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _sheikhList(BuildContext context) {
    final list = _sheikhs;
    if (list.isEmpty) return const _Empty('تظهر أسماء الشيوخ هنا حين تتصل بالإنترنت وتُجلب قائمة الكتب.');
    final brown = brownOf(context);
    return ListView(padding: const EdgeInsets.only(bottom: 120), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        child: Text(tr('اختر شيخًا لترى الدرر المقتبسة من كتبه. وثبّت من تحب بعلامة الدبوس، إلى أربعة، فيظهرون في الأعلى.'),
            style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
      ),
      for (final a in list)
        InkWell(
          onTap: () => _openSheikh(a),
          child: Container(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _line(context)))),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
            child: Row(children: [
              DurarAvatar(a, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink(context))),
                  Text('${ar(s.all.where((d) => shortAuthor(d.author) == a).length)} ${tr('درّة')}', style: TextStyle(fontSize: 12, color: softInk(context))),
                ]),
              ),
              IconButton(
                tooltip: tr(s.isFav(a) ? 'أزله من الأعلى' : 'ثبّته في الأعلى'),
                onPressed: () {
                  if (!s.toggleFav(a)) toast(context, 'المفضّلون أربعة. أزل واحدًا أولًا.');
                },
                icon: Icon(s.isFav(a) ? Icons.push_pin_rounded : Icons.push_pin_outlined, size: 20, color: s.isFav(a) ? brown : softInk(context)),
              ),
            ]),
          ),
        ),
    ]);
  }

  Widget _feed(BuildContext context) {
    if (tab == 2 && q.isEmpty) return _sheikhList(context);
    final l = _filtered();
    if (l.isEmpty) {
      if (q.isNotEmpty) return const _Empty('لا درر بهذا اللفظ.');
      if (tab == 1) return const _Empty('لم تتابع أحدًا بعد.\nاضغط على اسم قارئ لتفتح صفحته، ثم اضغط «متابعة»، فتظهر درره هنا.');
      return const _Empty('لا درر بعد.\nافتح كتابًا أو تفسيرًا، وظلّل النص الذي أعجبك، ثم اضغط علامة «درر».', toBooks: true);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // near the end: the hundred before these
        if (n.metrics.axis == Axis.vertical && n.metrics.pixels > n.metrics.maxScrollExtent - 900) Cloud.I.loadMore();
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 120),
        itemCount: l.length,
        itemBuilder: (c, i) => DurraRow(l[i], key: ValueKey(l[i].id)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([s, Kutub.I]),
      builder: (context, _) {
        final ink = _ink(context);
        return ColoredBox(
          color: _bg(context),
          child: SafeArea(
            bottom: false,
            child: Column(children: [
              // the top line: his own page, the name of the place, the search
              SizedBox(
                height: 52,
                child: searching
                    ? Row(children: [
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _qc,
                            autofocus: true,
                            onChanged: (v) => setState(() => q = v.trim()),
                            decoration: InputDecoration(
                              hintText: tr('ابحث في الدرر: نص، كتاب، شيخ'),
                              isDense: true,
                              filled: true,
                              fillColor: _line(context),
                              prefixIcon: const Icon(Icons.search_rounded, size: 20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            searching = false;
                            q = '';
                            _qc.clear();
                          }),
                          child: Text(tr('إلغاء')),
                        ),
                      ])
                    : Row(children: [
                        const SizedBox(width: 14),
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: s.shownName))),
                          child: DurarAvatar(s.shownName, size: 32),
                        ),
                        Expanded(
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            DurarIcon(size: 22, color: brownOf(context)),
                            const SizedBox(width: 6),
                            Text('دُرَر', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 30, fontWeight: FontWeight.w700, height: 1.25, color: ink)),
                          ]),
                        ),
                        IconButton(
                            tooltip: tr('المنتدى'),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForumScreen())),
                            icon: Icon(Icons.forum_outlined, color: ink)),
                        ListenableBuilder(
                          listenable: Cloud.I,
                          builder: (context, _) => IconButton(
                              tooltip: tr('الإشعارات والتحديات'),
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotifScreen())),
                              icon: Badge(
                                  isLabelVisible: Cloud.I.inbox.any((e) => e['k'] == 'ch'),
                                  backgroundColor: const Color(0xFFB3352E),
                                  smallSize: 9,
                                  child: Icon(Icons.notifications_none_rounded, color: ink))),
                        ),
                        IconButton(tooltip: tr('البحث'), onPressed: () => setState(() => searching = true), icon: Icon(Icons.search_rounded, color: ink)),
                        GlassMenuButton<int>(
                          icon: Icon(Icons.tune_rounded, color: ink),
                          items: const [(0, 'كل الدرر', Icons.auto_stories_outlined), (1, 'من تتابعهم', Icons.people_outline_rounded), (2, 'الشيوخ', Icons.school_outlined)],
                          onSelected: (v) => setState(() => tab = v),
                        ),
                        const SizedBox(width: 4),
                      ]),
              ),
              ListenableBuilder(
                listenable: Cloud.I,
                builder: (context, _) => Cloud.I.notice.isEmpty
                    ? const SizedBox.shrink()
                    : Container(
                        key: _NoticeSeen.mark(),
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        decoration: BoxDecoration(color: const Color(0xFFB3352E).withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10)),
                        child: Text(Cloud.I.notice, style: const TextStyle(color: Color(0xFFB3352E), fontWeight: FontWeight.w700, height: 1.6)),
                      ),
              ),
              if (!searching) const ArenaStrip(),
              if (!searching && tab == 0) const PinnedCard(),
              if (tab != 0 && !searching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(children: [
                    Text(tr(tab == 1 ? 'من تتابعهم' : 'الشيوخ'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => setState(() => tab = 0),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(tr('كل الدرر'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: brownOf(context))),
                      ),
                    ),
                  ]),
                ),
              if (s.fav.isNotEmpty) _favs(context),
              Expanded(child: Stack(children: [const Positioned.fill(child: _Backdrop()), Positioned.fill(child: _feed(context))])),
            ]),
          ),
        );
      },
    );
  }
}

/// A small tidy heading above a group of rows.
Widget _heading(BuildContext c, String t) => Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _line(c)))),
      child: Row(children: [
        Container(width: 3, height: 15, decoration: BoxDecoration(color: brownOf(c), borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Text(tr(t), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink(c))),
      ]),
    );

Widget _count(BuildContext c, int n, String label) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 18),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(ar(n), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _ink(c))),
        const SizedBox(width: 4),
        Text(tr(label), style: TextStyle(fontSize: 12.5, color: softInk(c))),
      ]),
    );

/// A sheikh's page: his name, his books in the library, and what the readers quoted from him.
class DurarSheikhScreen extends StatelessWidget {
  final String name;
  const DurarSheikhScreen({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final s = DurarStore.I;
    return ListenableBuilder(
      listenable: Listenable.merge([s, Kutub.I]),
      builder: (context, _) {
        final ink = _ink(context);
        final brown = brownOf(context);
        final l = s.all.where((d) => shortAuthor(d.author) == name).toList();
        final books = Kutub.I.list.where((b) => shortAuthor(b.author) == name).toList();
        final fav = s.isFav(name);
        return Scaffold(
          backgroundColor: _bg(context),
          appBar: AppBar(backgroundColor: _bg(context), surfaceTintColor: Colors.transparent, title: Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(children: [
                DurarAvatar(name, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                    const SizedBox(height: 6),
                    Row(children: [_count(context, l.length, 'درّة'), _count(context, books.length, 'كتاب')]),
                  ]),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: fav ? brown : ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), visualDensity: VisualDensity.compact),
                  onPressed: () {
                    if (!s.toggleFav(name)) toast(context, 'المفضّلون أربعة. أزل واحدًا أولًا.');
                  },
                  icon: Icon(fav ? Icons.push_pin_rounded : Icons.push_pin_outlined, size: 17),
                  label: Text(tr(fav ? 'مثبَّت' : 'تثبيت')),
                ),
              ]),
            ),
            if (books.isNotEmpty) ...[
              _heading(context, 'كتبه في المكتبة'),
              for (final b in books)
                InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KutubScreen())),
                  child: Container(
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _line(context)))),
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 11, 10, 11),
                    child: Row(children: [
                      Icon(Icons.menu_book_outlined, size: 19, color: brown),
                      const SizedBox(width: 10),
                      Expanded(child: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink))),
                      Text('${ar(b.pages)} ${tr('صفحة')}', style: TextStyle(fontSize: 12, color: softInk(context))),
                      const SizedBox(width: 4),
                      FwdIcon(size: 18, color: softInk(context)),
                    ]),
                  ),
                ),
            ],
            _heading(context, 'الدرر من كتبه'),
            if (l.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Text(tr('لا درر من كتبه بعد. افتح كتابًا له، وظلّل النص، ثم اضغط علامة «درر».'),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.9, color: softInk(context))),
              )
            else
              for (final d in l) DurraRow(d, key: ValueKey(d.id)),
          ]),
        );
      },
    );
  }
}

/// A reader's page: his name, and his quotes in tabs. His own page also holds what he saved and liked.
class DurarProfileScreen extends StatefulWidget {
  final String name;
  const DurarProfileScreen({super.key, required this.name});
  @override
  State<DurarProfileScreen> createState() => _DurarProfileScreenState();
}

class _DurarProfileScreenState extends State<DurarProfileScreen> {
  int tab = 0;
  DurarStore get s => DurarStore.I;

  /// Opened as his own page; it stays his when he changes his name on it.
  late final bool _mine = DurarStore.I.isMe(widget.name);

  Future<void> _rename() async {
    final c = TextEditingController(text: s.name);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('اسمك في «درر»')),
        content: TextField(controller: c, autofocus: true, maxLength: 30, decoration: InputDecoration(hintText: tr('الاسم الذي يظهر فوق دررك'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('حفظ'))),
        ],
      ),
    );
    if (v != null) s.setName(v);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        // his own page follows his name when he changes it
        final me = s.isMe(widget.name) || _mine;
        final name = me ? s.shownName : widget.name;
        final ink = _ink(context);
        final soft = softInk(context);
        final his = s.all.where((d) => me ? s.owns(d) : d.by == name).toList();
        final lists = <(String, List<Durra>, String)>[
          ('الدرر', his, me ? 'لم تنشر درّة بعد.' : 'لم ينشر درّة بعد.'),
          if (me) ('أعدتُ نشره', s.all.where((d) => d.reposted).toList(), 'ما تعيد نشره يبقى هنا في صفحتك.'),
          if (me) ('محفوظاتي', s.all.where((d) => d.saved).toList(), 'ما تحفظه بعلامة الحفظ تجده هنا، ولا يراه غيرك.'),
          if (me) ('أعجبني', s.all.where((d) => d.liked).toList(), 'ما يعجبك تجده هنا، ولا يراه غيرك.'),
        ];
        final t = tab.clamp(0, lists.length - 1);
        final l = lists[t].$2;
        final following = s.follows_(name);
        return Scaffold(
          backgroundColor: _bg(context),
          appBar: AppBar(
              backgroundColor: _bg(context),
              surfaceTintColor: Colors.transparent,
              title: Text(me ? tr('صفحتي') : name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: brownOf(context), width: 2.5)),
                  child: DurarAvatar(name, size: 84),
                ),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(name, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 27, fontWeight: FontWeight.w700, height: 1.4, color: ink))),
                  if (name == Cloud.ownerName || Cloud.I.mods.values.any((m) => m['name'] == name)) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.verified_rounded, size: 20, color: brownOf(context)),
                  ],
                ]),
                if (me)
                  Text('${tr('نشرت اليوم')} ${ar(s.todayCount)} ${tr('من')} ${ar(DurarStore.perDay)}', style: TextStyle(fontSize: 12, color: soft)),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (me) ...[
                    SizedBox(width: 170, child: SoftButton(label: tr('حرّر اسمك'), icon: Icons.edit_outlined, height: 46, onTap: _rename)),
                    const SizedBox(width: 10),
                    SizedBox(
                        width: 150,
                        child: SoftButton(
                            label: tr('راسل المطوّر'),
                            icon: Icons.mail_outline_rounded,
                            height: 46,
                            soft: true,
                            onTap: () {
                              if (!Cloud.I.signedIn) {
                                toast(context, 'ادخل بحسابك أولًا.');
                                return;
                              }
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => Cloud.I.isDev ? const InboxScreen() : DmScreen(who: Cloud.I.uid, name: name)));
                            })),
                  ] else
                    SizedBox(width: 180, child: SoftButton(label: tr(following ? 'تتابعه' : 'متابعة'), icon: following ? Icons.check_rounded : Icons.person_add_alt_rounded, height: 46, soft: following, onTap: () => s.toggleFollow(name))),
                ]),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: Border.all(color: _line(context)), borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    for (final e in [
                      (his.length, 'الدرر'),
                      (his.fold<int>(0, (a, d) => a + d.likes), 'الإعجابات'),
                      (his.fold<int>(0, (a, d) => a + d.views), 'المشاهدات'),
                      if (me) (s.follows.length, 'يتابع'),
                    ])
                      Expanded(
                        child: Column(children: [
                          Text(ar(e.$1), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
                          Text(tr(e.$2), style: TextStyle(fontSize: 12, color: soft)),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
            if (me) const _LifeLine(),
            if (me) const MyStrip(),
            if (me) const _AccountLine(),
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: _line(context)), bottom: BorderSide(color: _line(context)))),
              child: Row(children: [
                for (var i = 0; i < lists.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => tab = i),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(tr(lists[i].$1), style: TextStyle(fontSize: 13.5, fontWeight: t == i ? FontWeight.w800 : FontWeight.w600, color: t == i ? ink : soft)),
                          ),
                        ),
                        Container(height: 3, width: t == i ? 40 : 0, decoration: BoxDecoration(color: brownOf(context), borderRadius: BorderRadius.circular(2))),
                      ]),
                    ),
                  ),
              ]),
            ),
            Expanded(
              child: l.isEmpty
                  ? _Empty(lists[t].$3)
                  : ListView.builder(padding: const EdgeInsets.only(bottom: 40), itemCount: l.length, itemBuilder: (c, i) => DurraRow(l[i], key: ValueKey(l[i].id))),
            ),
          ]),
        );
      },
    );
  }
}

/// The sheet that shows a marked text before it is published as a quote.
Future<void> publishDurra(BuildContext context,
    {required String text, required String book, required String title, required String author, required String cite, required int page, String ayah = '', int g = -1}) async {
  final s = DurarStore.I;
  await s.load();
  if (!context.mounted) return;
  final t = text.trim().replaceAll(RegExp(r'\s*\n\s*'), ' ');
  if (t.isEmpty) {
    toast(context, 'ظلّل النص الذي تريد اقتباسه أولًا: اضغط عليه مطوّلًا ثم اسحب.');
    return;
  }
  final why = s.check(t);
  if (why != null) {
    toast(context, why);
    return;
  }
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _bg(context),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('انشرها في «درر»'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _ink(ctx))),
          const SizedBox(height: 10),
          if (ayah.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('﴿$ayah﴾', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 20, height: 1.9, color: brownOf(ctx))),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.4),
            child: SingleChildScrollView(
              child: Text(t, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Scheherazade', fontSize: 20, height: 1.85, color: _ink(ctx))),
            ),
          ),
          const SizedBox(height: 8),
          Text('[$title${cite.isEmpty ? '' : ' ($cite)'}]', style: TextStyle(fontSize: 12.5, color: softInk(ctx))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('انشر')),
              ),
            ),
            const SizedBox(width: 10),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          ]),
        ]),
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  s.add(text: t, book: book, title: title, author: author, cite: cite, page: page, ayah: ayah, g: g);
  toast(context, 'نُشرت في «درر»');
}


/// On his own page: the account that carries his quotes to everyone.
class _AccountLine extends StatelessWidget {
  const _AccountLine();
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final ink = _ink(context), soft = softInk(context);
        if (c.signedIn) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(children: [
              Icon(Icons.cloud_done_outlined, size: 18, color: soft),
              const SizedBox(width: 8),
              Expanded(child: Text(c.email.isEmpty ? tr('حسابك مربوط') : c.email, textDirection: TextDirection.ltr, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft))),
              TextButton(onPressed: c.signOut, child: Text(tr('خروج'), style: TextStyle(color: soft))),
            ]),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(border: Border.all(color: _line(context)), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(
                child: Text(tr('دررك الآن على هاتفك فقط. ادخل بحسابك لتصل إلى الجميع، وتبقى لك إن غيّرت الهاتف.'), style: TextStyle(fontSize: 13, height: 1.7, color: ink)),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: _bg(context), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: c.busy
                    ? null
                    : () async {
                        final err = await c.signIn();
                        if (err != null && context.mounted) toast(context, err);
                      },
                child: Text(tr(c.busy ? 'لحظة…' : 'ادخل بحساب جوجل')),
              ),
            ]),
          ),
        );
      },
    );
  }
}

String _span(int sec) {
  final m = sec ~/ 60;
  if (m < 60) return '${ar(m)} د';
  final h = m ~/ 60;
  return h < 100 ? '${ar(h)} س ${ar(m % 60)} د' : '${ar(h)} س';
}

/// His lifetime in the app: how long he read and listened, how often he recited, the days he came.
class _LifeLine extends StatelessWidget {
  const _LifeLine();
  @override
  Widget build(BuildContext context) {
    final u = UseTime.I;
    return ListenableBuilder(
      listenable: Listenable.merge([u, AppSettings.I]),
      builder: (context, _) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.07), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          for (final e in [
            (_span(u.rd), 'قراءة'),
            (_span(u.ls), 'استماع'),
            (ar(u.ts), 'تسميع'),
            (ar(u.days), 'يوم نشاط'),
            (ar(ArenaMine.wins), 'صفحة أتقنها'),
          ])
            Expanded(
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(e.$1, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink(context)))),
                FittedBox(fit: BoxFit.scaleDown, child: Text(tr(e.$2), style: TextStyle(fontSize: 11.5, color: softInk(context)))),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Tells the account that the developer's notice was shown to this reader (counted once).
class _NoticeSeen {
  static Key? mark() {
    Cloud.I.noticeSeen();
    return null;
  }
}
