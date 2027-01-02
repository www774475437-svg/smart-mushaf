import 'dart:async';
import 'package:flutter/cupertino.dart' show CupertinoSliverRefreshControl;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'mushaf_ayah.dart';
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/share.dart';

import '../data/kutub.dart';
import '../data/quran.dart' show normalizeAr, QuranData;
import '../data/layout.dart' show MushafLayout;
import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import '../services/use_time.dart';
import 'arena.dart';
import 'account.dart' show AccountScreen;
import 'durar_account.dart';
import 'support_badge.dart';
import 'durar_forum.dart';
import 'durar_more.dart';
import 'durar_how.dart';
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
    final face = Cloud.I.faceOf(n);
    if (face != null) {
      return ClipOval(
        child: Image.memory(face, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => SizedBox(width: size, height: size)),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
      child: Text(n.characters.first, style: TextStyle(color: Colors.white, fontSize: size * 0.46, fontWeight: FontWeight.w700, height: 1.1)),
    );
  }
}

/// He chooses a picture for his account: it goes to be looked at, and shows to the others once accepted.
Future<void> pickFace(BuildContext context) async {
  final c = Cloud.I;
  if (!c.signedIn) {
    toast(context, 'ادخل بحسابك أولًا.');
    return;
  }
  final v = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tr('تُراجَع الصورة قبل أن يراها الناس. لا تضع صورة لذوات الأرواح (إنسان أو حيوان)، ولا صورة مخلّة أو مخالفة؛ اختر منظرًا أو زخرفة أو كتابة.'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.7, color: softInk(ctx))),
        ),
        ListTile(leading: const Icon(Sf.photo_library_outlined), title: Text(tr('اختر صورة من الهاتف')), onTap: () => Navigator.pop(ctx, 'pick')),
        if (c.myFace != null) ListTile(leading: const Icon(Sf.delete_outline_rounded), title: Text(tr('أزل صورتي')), onTap: () => Navigator.pop(ctx, 'drop')),
      ]),
    ),
  );
  if (v == 'drop') {
    await c.faceDrop();
    if (context.mounted) toast(context, 'أُزيلت صورتك');
    return;
  }
  if (v != 'pick') return;
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 128, maxHeight: 128, imageQuality: 50);
    if (x == null) return;
    final err = await c.faceSend(await x.readAsBytes());
    if (context.mounted) toast(context, err ?? 'أُرسلت صورتك للمراجعة، وتظهر للناس بعد قبولها');
  } catch (_) {
    if (context.mounted) toast(context, 'تعذّر فتح الصور');
  }
}

/// The quotes nearest to one: of the same ayah, the same book or sheikh, the same reader, or sharing
/// its words. No quote twice, and the readers mixed so that one does not follow himself.
List<Durra> relatedDurar(Durra d) {
  final s = DurarStore.I;
  Set<String> words(Durra x) => {
        for (final w in normalizeAr('${x.ayah} ${x.text}').split(RegExp(r'\s+')))
          if (w.length >= 4) w
      };
  final mine = words(d);
  final seen = <String>{normalizeAr(d.text)};
  final scored = <(double, Durra)>[];
  final rest = <Durra>[];
  for (final x in s.all) {
    if (x.id == d.id) continue;
    if (!Cloud.I.isDev && Cloud.I.isHidden(x)) continue;
    if (!seen.add(normalizeAr(x.text))) continue;
    var sc = words(x).intersection(mine).length * 1.5;
    if (d.g >= 0 && x.g == d.g) sc += 4;
    if (d.book.isNotEmpty && x.book == d.book) {
      sc += 3;
    } else if (shortAuthor(x.author) == shortAuthor(d.author)) {
      sc += 2;
    }
    if (x.by == d.by) sc += 2;
    if (sc > 0) {
      scored.add((sc, x));
    } else {
      rest.add(x);
    }
  }
  scored.sort((a, b) => b.$1.compareTo(a.$1));
  final pool = [for (final e in scored.take(40)) e.$2, ...rest.take(scored.length >= 12 ? 0 : 12 - scored.length)];
  final out = <Durra>[];
  while (pool.isNotEmpty) {
    final i = out.isEmpty ? 0 : pool.indexWhere((x) => x.by != out.last.by);
    out.add(pool.removeAt(i < 0 ? 0 : i));
  }
  return out;
}

/// One quote opened by itself, and under it the quotes near it, to go on reading.
class DurraScreen extends StatelessWidget {
  final Durra d;
  const DurraScreen(this.d, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([DurarStore.I, Cloud.I]),
      builder: (context, _) {
        final l = relatedDurar(d);
        return Scaffold(
          backgroundColor: _bg(context),
          appBar: GlassAppBar(
              backgroundColor: _bg(context),
              surfaceTintColor: Colors.transparent,
              title: Text('دُرَّة', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 26, fontWeight: FontWeight.w700, color: _ink(context)))),
          body: ListView.builder(
            padding: EdgeInsets.only(bottom: barRoom(context) + 20),
            itemCount: l.length + 2,
            itemBuilder: (c, i) {
              if (i == 0) return DurraRow(d, open: false, key: ValueKey('h${d.id}'));
              if (i == 1) return l.isEmpty ? const SizedBox.shrink() : _heading(context, 'درر في معناها');
              return DurraRow(l[i - 2], key: ValueKey(l[i - 2].id));
            },
          ),
        );
      },
    );
  }
}

/// The address of a quote on the app's site: shared, it shows the quote as a card, and opens it in the
/// app for whoever has it.
String durraLink(Durra d) => 'https://tibyanalquran.com/d/${d.cid.isNotEmpty ? d.cid : d.id}';

/// Opens a quote that came by its link (its cloud number or its own); unknown here, «درر» opens.
void openDurraById(BuildContext context, String id, VoidCallback orElse) {
  Durra? hit;
  for (final d in DurarStore.I.all) {
    if (d.cid == id || d.id == id) {
      hit = d;
      break;
    }
  }
  if (hit == null) {
    orElse();
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurraScreen(hit!)));
}

/// Shares a quote as its link, with its words and source above it.
Future<void> shareDurra(BuildContext context, Durra d) async {
  final box = context.findRenderObject() as RenderBox?;
  await Share.share('${d.copyText}\n\n${durraLink(d)}',
      subject: 'دُرَّة من تبيان القرآن', sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size);
}

/// Opens the page of the book a quote was taken from, downloading the book when it is not on the phone.
Future<void> openDurraSource(BuildContext context, Durra d) async {
  // a quote from a tafsir leads to its ayah in the mushaf
  if (d.g >= 0) {
    MushafScreen.open(context, d.page.clamp(1, 604), flashG: d.g);
    return;
  }
  final k = Kutub.I;
  // a book since moved to a free edition: the quote finds its page there by its words
  final moved = kKitabMoved[d.book];
  final id = moved != null && !k.have.contains(d.book) ? moved : d.book;
  var b = await k.open(id);
  if (b == null) {
    if (k.list.isEmpty) await k.load();
    final info = k.info(id);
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
    b = await k.open(id);
  }
  if (b == null || !context.mounted) return;
  final at = id != d.book ? (kitabPageOf(b, d.text) ?? 0) : d.page;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: id, book: b!, start: at.clamp(0, b.pages.length - 1))));
}

/// A piece of this page made small, as if a picture had been taken of it: its own rows in its own colours,
/// shrunk, and melting away at the foot. It is only looked at; a press on it belongs to what holds it.
class DurarMini extends StatefulWidget {
  final List<Durra> items;
  final double height;
  const DurarMini(this.items, {super.key, this.height = 196});
  @override
  State<DurarMini> createState() => _DurarMiniState();
}

/// The quotes turn under the finger, one after another; at the last (or the first) the pull goes on to the
/// page the card stands in. Left alone it rises a hair and settles, so it is seen that more lies under it;
/// it stops once he has turned it himself.
class _DurarMiniState extends State<DurarMini> {
  final _pc = PageController();
  Timer? _beat;
  int _nods = 0;

  @override
  void initState() {
    super.initState();
    _beat = Timer.periodic(const Duration(seconds: 5), (_) => _nod());
  }

  Future<void> _nod() async {
    if (!mounted || widget.items.length < 2 || !_pc.hasClients) return;
    if (!TickerMode.of(context) || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    if (_nods++ >= 3) {
      _beat?.cancel();
      return;
    }
    if (_pc.offset != 0) return;
    _nodding = true;
    await _pc.animateTo(13, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
    if (mounted && _pc.hasClients && _pc.offset < 20) await _pc.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutBack);
    _nodding = false;
  }

  /// It rises by itself now: its settling goes a hair past the end, and that is no pull of the page. (It was taken
  /// for one, and stopped the library's page under the finger that was turning it.)
  bool _nodding = false;

  @override
  void dispose() {
    _beat?.cancel();
    _pc.dispose();
    super.dispose();
  }

  /// What is pulled past the ends moves the page round the card.
  bool _past(OverscrollNotification n) {
    if (_nodding && n.dragDetails == null) return true;
    final p = Scrollable.maybeOf(context)?.position;
    if (p != null && p.hasContentDimensions) {
      p.jumpTo((p.pixels + n.overscroll).clamp(p.minScrollExtent, p.maxScrollExtent));
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    const k = 0.72;
    final bg = _bg(context);
    const r = BorderRadius.all(Radius.circular(18));
    return LayoutBuilder(builder: (c, box) {
      final w = box.maxWidth / k;
      return Container(
        height: widget.height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: bg, borderRadius: r, border: Border.all(color: _line(c))),
        child: NotificationListener<OverscrollNotification>(
          onNotification: _past,
          child: Listener(
            onPointerDown: (_) => _beat?.cancel(),
            child: PageView.builder(
              controller: _pc,
              scrollDirection: Axis.vertical,
              physics: const _QuickTurn(parent: ClampingScrollPhysics()),
              itemCount: widget.items.length,
              itemBuilder: (c, i) => Container(
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(color: bg),
                foregroundDecoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0), bg.withValues(alpha: 0.96)], stops: const [0, 0.72, 1]),
                ),
                child: IgnorePointer(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: w,
                    maxWidth: w,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: Transform.scale(
                      scale: k,
                      alignment: Alignment.topCenter,
                      child: Material(type: MaterialType.transparency, child: DurraRow(widget.items[i], open: false)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// The quotes turn as the mushaf's pages do: closely under the finger, settling quickly and firmly. The
/// stock turn came to its place and then crept the last little way slowly, which read as a stutter.
class _QuickTurn extends PageScrollPhysics {
  const _QuickTurn({super.parent});
  @override
  _QuickTurn applyTo(ScrollPhysics? ancestor) => _QuickTurn(parent: buildParent(ancestor));
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.4, stiffness: 420, ratio: 1.0);
  @override
  double get minFlingVelocity => 60;
  @override
  double get dragStartDistanceMotionThreshold => 2;
}

/// The ayah a quote stands under, written as the mushaf writes it: its own words with their marks, in
/// the mushaf's own font (the quote keeps the bare letters, which is what the search reads). What is
/// not one whole ayah of the mushaf stays as it was kept.
class DurraAyah extends StatelessWidget {
  final String ayah;
  final int g;
  final double size;
  const DurraAyah(this.ayah, this.g, {super.key, this.size = 21});

  /// The ayah's own writing and its font, or null where the kept words are not that ayah whole.
  static (String, String)? own(String ayah, int g) {
    final q = QuranData.I;
    if (g < 0 || g >= q.ayahs.length || g >= q.clean.length || q.clean[g].trim() != ayah.trim()) return null;
    final t = q.ayahs[g].text.trim();
    return t.isEmpty ? null : (t, MushafLayout.I.textFamily);
  }

  @override
  Widget build(BuildContext context) {
    final o = own(ayah, g);
    // a whole ayah: the very letters of the mushaf with the colours of tajweed, as «آية اليوم» is written
    if (o != null) {
      return SizedBox(
        width: double.infinity,
        child: MushafAyah(g, size: size + 1, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context), align: WrapAlignment.start),
      );
    }
    return Text('﴿${o?.$1 ?? ayah}﴾',
        textDirection: TextDirection.rtl,
        style: TextStyle(fontFamily: o?.$2 ?? 'UthmanicHafs', fontFamilyFallback: const ['UthmanicHafs'], fontSize: size, height: 1.9, color: brownOf(context)));
  }
}

/// One quote in the list.
class DurraRow extends StatelessWidget {
  final Durra d;

  /// A press on the words opens the quote by itself with those near it (not on that page's own head).
  final bool open;
  const DurraRow(this.d, {super.key, this.open = true});

  void _open(BuildContext c) {
    if (open) Navigator.of(c).push(MaterialPageRoute(builder: (_) => DurraScreen(d)));
  }

  void _person(BuildContext c) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: d.by)));

  Future<void> _more(BuildContext c) async {
    final v = await showModalBottomSheet<String>(
      context: c,
      backgroundColor: _bg(c),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Sf.chrome_reader_mode_outlined), title: Text(tr(d.g >= 0 ? 'افتح الآية في المصحف' : 'افتح الصفحة في الكتاب')), onTap: () => Navigator.pop(ctx, 'src')),
          ListTile(leading: const Icon(Sf.create_new_folder_outlined), title: Text(tr('أضفها إلى مجموعة')), onTap: () => Navigator.pop(ctx, 'col')),
          if (Cloud.I.isDev && !d.sample) ListTile(leading: const Icon(Sf.admin_panel_settings_outlined), title: Text(tr('إجراءات المطوّر')), onTap: () => Navigator.pop(ctx, 'dev')),
          if (d.mine || d.sample) ListTile(leading: const Icon(Sf.delete_outline_rounded), title: Text(tr('احذف الدرّة')), onTap: () => Navigator.pop(ctx, 'del')),
          if (!d.mine && !d.sample) ListTile(leading: const Icon(Sf.flag_outlined), title: Text(tr('بلّغ عن الدرّة')), onTap: () => Navigator.pop(ctx, 'rep')),
          if (!d.mine && !d.sample) ListTile(leading: const Icon(Sf.block_rounded), title: Text('${tr('احجب')} ${d.by}'), onTap: () => Navigator.pop(ctx, 'blk')),
        ]),
      ),
    );
    if (!c.mounted) return;
    if (v == 'src') openDurraSource(c, d);
    if (v == 'del') DurarStore.I.remove(d);
    if (v == 'col') addToCollection(c, d);
    if (v == 'dev') devDurraMenu(c, d);
    if (v == 'rep') reportDurraSheet(c, d);
    if (v == 'blk') blockReader(c, d.uid, d.by);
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
              // the mark of one who supports the sheikhs of «المقرأة», beside his name
              if (d.uid.isNotEmpty) SupportBadge(uid: d.uid, size: 16),
              Text('  ·  ${_ago(d.at)}', style: TextStyle(fontSize: 12.5, color: soft)),
              const Spacer(),
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _more(context),
                child: Padding(padding: const EdgeInsets.all(4), child: Icon(Sf.more_horiz_rounded, size: 19, color: soft)),
              ),
            ]),
            if (d.reposted)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Row(children: [
                  Icon(Sf.repeat_rounded, size: 13, color: soft),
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
                child: DurraAyah(d.ayah, d.g),
              ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(context),
              child: SizedBox(
                width: double.infinity,
                child: Text(Cloud.I.textOf(d), textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Scheherazade', fontSize: 20, height: 1.85, color: ink)),
              ),
            ),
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
                  Icon(d.g >= 0 ? Sf.auto_stories_outlined : Sf.menu_book_outlined, size: 17, color: brownOf(context)),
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
              act(Sf.copy_rounded, 'نسخ', () {
                Clipboard.setData(ClipboardData(text: d.copyText));
                toast(context, 'نُسخت الدرّة مع مصدرها');
              }),
              act(Sf.repeat_rounded, 'إعادة نشر', () => s.repost(d), on: d.reposted ? const Color(0xFF1E8A5A) : null, n: d.reposts > 0 ? ar(d.reposts) : null),
              act(d.liked ? Sf.thumb_up_alt_rounded : Sf.thumb_up_alt_outlined, 'إعجاب', () {
                final was = d.liked;
                s.like(d);
                // a guest's like stays on his phone: the pane of signing in is offered, and may be put away
                if (!was && Cloud.I.ready && !Cloud.I.signedIn) {
                  durarSignIn(context, line: tr('سجّل دخولك ليُحسب إعجابك ويصل إلى صاحب الدرّة.'));
                }
              }, on: d.liked ? const Color(0xFF1565C0) : null, n: d.likes > 0 ? ar(d.likes) : (d.liked ? ar(1) : null)),
              act(Sf.bar_chart_rounded, 'المشاهدات', () {}, n: ar(d.views)),
              act(d.saved ? Sf.bookmark_rounded : Sf.bookmark_border_rounded, 'حفظ', () => s.save(d), on: d.saved ? kGoldDeep : null),
              act(Sf.ios_share_rounded, 'مشاركة', () => shareDurra(context, d)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// What heads the list of quotes and goes up with them: only a word the developer himself pinned. The quotes
/// begin at once under the top line (asked 2027-01-01): the arena's strip, the offer of the film and the quote
/// of the day no longer stand over them; the arena and the film are in the page's menu.
class _FeedHead extends StatelessWidget {
  const _FeedHead();
  @override
  Widget build(BuildContext context) => const Column(mainAxisSize: MainAxisSize.min, children: [SizedBox(height: 2), PinnedCard()]);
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
                icon: const Icon(Sf.menu_book_outlined, size: 19),
                label: Text(tr('افتح كتب أهل العلم')),
              ),
            ],
          ]),
        ),
      );
}

class DurarScreen extends StatefulWidget {
  /// For the pictures of a test: as the developer sees the page, or as a reader does.
  static bool? peekMod;
  const DurarScreen({super.key});
  @override
  State<DurarScreen> createState() => _DurarScreenState();
}

class _DurarScreenState extends State<DurarScreen> {
  int tab = 0;
  bool searching = false;
  String q = '';
  final _qc = TextEditingController();
  final _sc = ScrollController();

  /// The time of the newest quote he was shown. What came after it waits until he asks for it, as on the other
  /// pages of people's words (asked 2027-01-01). Below one: he has just entered the app, and everything is shown,
  /// the new with the old; what comes while he is here waits behind «منشورات جديدة».
  int _shownAt = -1;
  bool _down = false, _bringing = false;

  DurarStore get s => DurarStore.I;

  int get _newest => s.all.fold<int>(0, (a, d) => d.at > a ? d.at : a);
  bool _waits(Durra d) => _shownAt > 0 && d.at > _shownAt && !s.owns(d) && (Cloud.I.isDev || !Cloud.I.isHidden(d));

  /// A press on «منشورات جديدة»: back to the head of the page, what waited is shown, and the newest is asked for.
  Future<void> _showNew() async {
    HapticFeedback.selectionClick();
    setState(() {
      _down = false;
      _shownAt = _newest;
    });
    if (_sc.hasClients) _sc.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    await _bring();
  }

  /// Asks for what the others published since, and shows all of it: a pull from the top, and the press above.
  Future<void> _bring() async {
    if (_bringing) return;
    _bringing = true;
    try {
      await Cloud.I.sync().timeout(const Duration(seconds: 15));
    } catch (_) {}
    _bringing = false;
    if (mounted) setState(() => _shownAt = _newest);
  }

  @override
  void initState() {
    super.initState();
    s.load();
    Kutub.I.load();
    rootTab.addListener(_onTab);
    // the account, and what the others published: all of it is shown as the app is entered
    Cloud.I.init().then((_) {
      Cloud.I.inboxLoad();
      return _bring();
    }).catchError((_) {
      if (mounted) setState(() => _shownAt = _newest);
    });
  }

  /// He left «درر» for another section: when he comes back it shows all the quotes again, not the
  /// choice he had made («من تتابعهم» or «الشيوخ»), which he might not know how to leave.
  void _onTab() {
    if (rootTab.value != kTabDurar && tab != 0 && mounted) setState(() => tab = 0);
  }

  @override
  void dispose() {
    rootTab.removeListener(_onTab);
    _qc.dispose();
    _sc.dispose();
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
    if (q.isEmpty) l = l.where((d) => !_waits(d));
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
                icon: Icon(s.isFav(a) ? Sf.push_pin_rounded : Sf.push_pin_outlined, size: 20, color: s.isFav(a) ? brown : softInk(context)),
              ),
            ]),
          ),
        ),
    ]);
  }

  Widget _feed(BuildContext context) {
    if (tab == 2 && q.isEmpty) return _sheikhList(context);
    final l = _filtered();
    // «درّة اليوم» (and the offer of the film) head the list and go up with the quotes: they no longer
    // stand fixed over them, taking the page's room
    final head = !searching && tab == 0 ? 1 : 0;
    if (l.isEmpty && head == 1 && q.isEmpty) {
      return ListView(padding: const EdgeInsets.only(bottom: 120), children: const [
        _FeedHead(),
        Padding(padding: EdgeInsets.only(top: 30), child: _Empty('لا درر بعد.\nافتح كتابًا أو تفسيرًا، وظلّل النص الذي أعجبك، ثم اضغط علامة «درر».', toBooks: true)),
      ]);
    }
    if (l.isEmpty) {
      if (q.isNotEmpty) return const _Empty('لا درر بهذا اللفظ.');
      if (tab == 1) return const _Empty('لم تتابع أحدًا بعد.\nاضغط على اسم قارئ لتفتح صفحته، ثم اضغط «متابعة»، فتظهر درره هنا.');
      return const _Empty('لا درر بعد.\nافتح كتابًا أو تفسيرًا، وظلّل النص الذي أعجبك، ثم اضغط علامة «درر».', toBooks: true);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // near the end: the hundred before these
        if (n.metrics.axis == Axis.vertical && n.metrics.pixels > n.metrics.maxScrollExtent - 900) Cloud.I.loadMore();
        if (n.metrics.axis == Axis.vertical) {
          final down = n.metrics.pixels > 140;
          if (down != _down) setState(() => _down = down);
        }
        return false;
      },
      // a pull from the top asks for the newest, as everywhere people's words are read
      child: CustomScrollView(
        controller: _sc,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverRefreshControl(onRefresh: _bring),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 120),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (c, i) => i < head ? const _FeedHead() : DurraRow(l[i - head], key: ValueKey(l[i - head].id)),
                childCount: l.length + head,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([s, Kutub.I]),
      builder: (context, _) {
        final ink = _ink(context);
        final fresh = (tab == 2 || q.isNotEmpty) ? 0 : s.all.where(_waits).length;
        return ColoredBox(
          color: _bg(context),
          child: SafeArea(
            bottom: false,
            child: Column(children: [
              // the top line: his own page, the name of the place, the search
              SizedBox(
                height: 56,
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
                              prefixIcon: const Icon(Sf.search_rounded, size: 20),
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
                        // his own page: his picture with the word beside it, so that it is known for a door
                        // the same glass as the buttons at the other end, and of the same height
                        Pulse(
                          low: 0.94,
                          child: Glass(
                            radius: kTopH / 2,
                            lifted: false,
                            child: InkWell(
                            borderRadius: BorderRadius.circular(kTopH / 2),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: s.shownName))),
                            child: Container(
                              height: kTopH,
                              padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 12, 6),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                ListenableBuilder(listenable: Cloud.I, builder: (_, __) => DurarAvatar(s.shownName, size: 30)),
                                const SizedBox(width: 7),
                                Text(tr('ملفي'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink)),
                              ]),
                            ),
                          ),
                          ),
                        ),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('دُرَر', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 30, fontWeight: FontWeight.w700, height: 1.25, color: ink)),
                          ),
                        ),
                        TopPane([
                          // the forum: while it is hidden the readers do not find its mark at all, and for the
                          // developer (and who watches over it with him) the mark is red; shown, it is as the rest
                          ListenableBuilder(
                            listenable: Cloud.I,
                            builder: (context, _) {
                              final off = Cloud.I.forumHidden;
                              if (off && !(DurarScreen.peekMod ?? Cloud.I.isMod)) return const SizedBox.shrink();
                              return IconButton(
                                  tooltip: tr(off ? 'المنتدى مخفي عن الناس' : 'المنتدى'),
                                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForumScreen())),
                                  icon: Icon(Sf.forum_outlined, size: kTopIcon, color: off ? const Color(0xFFC0392B) : ink));
                            },
                          ),
                          ListenableBuilder(
                            listenable: Cloud.I,
                            builder: (context, _) => IconButton(
                                tooltip: tr('الإشعارات والتحديات'),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotifScreen())),
                                icon: Badge(
                                    isLabelVisible: Cloud.I.inbox.any((e) => e['k'] == 'ch'),
                                    backgroundColor: const Color(0xFFB3352E),
                                    smallSize: 9,
                                    child: Icon(Sf.notifications_none_rounded, size: kTopIcon, color: ink))),
                          ),
                          IconButton(tooltip: tr('البحث'), onPressed: () => setState(() => searching = true), icon: Icon(Sf.search_rounded, size: kTopIcon, color: ink)),
                          GlassMenuButton<int>(
                            icon: Icon(Sf.tune_rounded, size: kTopIcon, color: ink),
                            items: const [
                              (0, 'كل الدرر', Sf.auto_stories_outlined),
                              (1, 'من تتابعهم', Sf.people_outline_rounded),
                              (2, 'الشيوخ', Sf.school_outlined),
                              (4, 'ميدان الحفظ', Sf.emoji_events_outlined),
                              (3, 'كيف تضيف درّة', Sf.play_circle_outline_rounded),
                            ],
                            onSelected: (v) => v == 4
                                ? Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ArenaScreen()))
                                : (v == 3 ? DurarHow.open(context) : setState(() => tab = v)),
                          ),
                        ]),
                        const SizedBox(width: 14),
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
              Expanded(
                child: Stack(children: [
                  const Positioned.fill(child: _Backdrop()),
                  Positioned.fill(child: _feed(context)),
                  // «أضف درّة», always at hand above the bar
                  if (!searching)
                    PositionedDirectional(end: 14, bottom: MediaQuery.paddingOf(context).bottom + 12, child: const AddDurraPill()),
                  // new quotes came while he was here: a mark at the top; a press goes back to the head and brings them
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      ignoring: fresh == 0,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        offset: fresh > 0 ? Offset.zero : const Offset(0, -1.6),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: fresh > 0 ? 1 : 0,
                          child: Center(
                            child: Pulse(
                              low: 0.94,
                              child: Material(
                                color: brownOf(context),
                                elevation: 6,
                                shadowColor: Colors.black45,
                                shape: const StadiumBorder(),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _showNew,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      Icon(Sf.arrow_upward_rounded, size: 17, color: isDark(context) ? Colors.black : Colors.white),
                                      const SizedBox(width: 6),
                                      Text('${tr('منشورات جديدة')} ${ar(fresh)}',
                                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: isDark(context) ? Colors.black : Colors.white)),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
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
          appBar: GlassAppBar(backgroundColor: _bg(context), surfaceTintColor: Colors.transparent, title: Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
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
                  icon: Icon(fav ? Sf.push_pin_rounded : Sf.push_pin_outlined, size: 17),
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
                      Icon(Sf.menu_book_outlined, size: 19, color: brown),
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
      builder: (ctx) => GlassDialog(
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
          appBar: GlassAppBar(
              backgroundColor: _bg(context),
              surfaceTintColor: Colors.transparent,
              title: Text(me ? tr('صفحتي') : name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          body: ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 20), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(children: [
                // the head of the page: a band of the app's colour, and his picture standing on its edge
                SizedBox(
                  height: 150,
                  child: Stack(alignment: Alignment.topCenter, children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 96,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [
                            brownOf(context).withValues(alpha: isDark(context) ? 0.34 : 0.22),
                            brownOf(context).withValues(alpha: isDark(context) ? 0.10 : 0.06),
                          ]),
                        ),
                        child: Align(
                          alignment: const Alignment(-0.86, -0.1),
                          child: Text('دُرَر',
                              style: TextStyle(fontFamily: 'Ruqaa', fontSize: 54, height: 1, color: brownOf(context).withValues(alpha: isDark(context) ? 0.22 : 0.16))),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 46,
                      child: GestureDetector(
                        onTap: me ? () => pickFace(context) : null,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(color: _bg(context), shape: BoxShape.circle, border: Border.all(color: brownOf(context), width: 2.5)),
                            child: ListenableBuilder(listenable: Cloud.I, builder: (_, __) => DurarAvatar(name, size: 90)),
                          ),
                          if (me)
                            PositionedDirectional(
                              bottom: 2,
                              end: -2,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(color: brownOf(context), shape: BoxShape.circle, border: Border.all(color: _bg(context), width: 2.5)),
                                child: Icon(Sf.photo_camera_rounded, size: 16, color: isDark(context) ? Colors.black : Colors.white),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(name, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 27, fontWeight: FontWeight.w700, height: 1.4, color: ink))),
                  if (name == Cloud.ownerName || Cloud.I.mods.values.any((m) => m['name'] == name)) ...[
                    const SizedBox(width: 6),
                    Icon(Sf.verified_rounded, size: 20, color: brownOf(context)),
                  ],
                  // his mark as a supporter, seen by whoever opens his page
                  Builder(builder: (_) {
                    final uid = me ? Cloud.I.uid : (s.all.where((d) => d.by == name && d.uid.isNotEmpty).firstOrNull?.uid ?? '');
                    return uid.isEmpty ? const SizedBox.shrink() : SupportBadge(uid: uid, size: 21);
                  }),
                ]),
                if (me)
                  ListenableBuilder(
                    listenable: Cloud.I,
                    builder: (_, __) => Cloud.I.facePending
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(tr('صورتك بانتظار المراجعة، ولا يراها غيرك الآن'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: brownOf(context))),
                          )
                        : const SizedBox.shrink(),
                  ),
                if (me)
                  Text('${tr('نشرت اليوم')} ${ar(s.todayCount)} ${tr('من')} ${ar(DurarStore.perDay)}', style: TextStyle(fontSize: 12, color: soft)),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (me) ...[
                    Flexible(flex: 17, child: SizedBox(width: 170, child: SoftButton(label: tr('حرّر اسمك'), icon: Sf.edit_outlined, height: 46, onTap: _rename))),
                    const SizedBox(width: 10),
                    Flexible(flex: 15, child: SizedBox(
                        width: 150,
                        child: SoftButton(
                            label: tr('راسل المطوّر'),
                            icon: Sf.mail_outline_rounded,
                            height: 46,
                            soft: true,
                            onTap: () {
                              if (!Cloud.I.signedIn) {
                                toast(context, 'ادخل بحسابك أولًا.');
                                return;
                              }
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => Cloud.I.isDev ? const InboxScreen() : DmScreen(who: Cloud.I.uid, name: name)));
                            }))),
                  ] else
                    SizedBox(width: 180, child: SoftButton(label: tr(following ? 'تتابعه' : 'متابعة'), icon: following ? Sf.check_rounded : Sf.person_add_alt_rounded, height: 46, soft: following, onTap: () => s.toggleFollow(name))),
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
            if (l.isEmpty) SizedBox(height: 240, child: _Empty(lists[t].$3)) else for (final d in l) DurraRow(d, key: ValueKey(d.id)),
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
              child: DurraAyah(ayah, g, size: 20),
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
              Icon(Sf.cloud_done_outlined, size: 18, color: soft),
              const SizedBox(width: 8),
              Expanded(child: Text(c.email.isEmpty ? tr('حسابك مربوط') : c.email, textDirection: TextDirection.ltr, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft))),
              TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen())),
                  child: Text(tr('الحساب'), style: TextStyle(color: soft))),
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
                onPressed: c.busy ? null : () => durarSignIn(context),
                child: Text(tr(c.busy ? 'لحظة…' : 'ادخل بحسابك')),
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
