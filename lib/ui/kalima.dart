import 'dart:io';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/kalima.dart';
import '../services/settings.dart';
import '../services/share.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'page_route.dart';
import 'reader.dart';

/// «القرآن الكريم: كلمة في صورة»: its door on «تصفح», the page of all the words surah by surah, and the
/// page of one word: its picture, and under it the ayah and its tafsir as the mushaf's own pages show them.

/// The mark of the section: a small card in two halves, as each of its pictures is: a picture on one
/// side, and writing on the other.
class KalimaMark extends StatelessWidget {
  final double size;
  const KalimaMark({super.key, this.size = 58});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _MarkPaint(brownOf(context), isDark(context))));
}

class _MarkPaint extends CustomPainter {
  final Color tone;
  final bool dark;
  _MarkPaint(this.tone, this.dark);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h - 3), Radius.circular(w * 0.27));
    // the edge it stands up from
    canvas.drawRRect(box.shift(const Offset(0, 3)), Paint()..color = Color.lerp(tone, Colors.black, 0.45)!);
    canvas.save();
    canvas.clipRRect(box);
    // the half of writing: dark, with the word in gold and two lines under it
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF26211C));
    // the half of the picture: a sky, a sun and a hill
    final pic = Rect.fromLTWH(0, 0, w * 0.5, h);
    canvas.drawRect(pic, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFF3DFB0), Color.lerp(tone, Colors.white, 0.35)!]).createShader(pic));
    canvas.drawCircle(Offset(w * 0.30, h * 0.30), w * 0.085, Paint()..color = const Color(0xFFFFF6DC));
    canvas.drawPath(
        Path()
          ..moveTo(0, h * 0.78)
          ..quadraticBezierTo(w * 0.16, h * 0.44, w * 0.30, h * 0.66)
          ..quadraticBezierTo(w * 0.40, h * 0.54, w * 0.5, h * 0.70)
          ..lineTo(w * 0.5, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = Color.lerp(tone, Colors.black, 0.18)!);
    Paint line(Color c) => Paint()
      ..color = c
      ..strokeWidth = w * 0.062
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.62, h * 0.30), Offset(w * 0.86, h * 0.30), line(const Color(0xFFE8B84A)));
    canvas.drawLine(Offset(w * 0.62, h * 0.48), Offset(w * 0.86, h * 0.48), line(Colors.white.withValues(alpha: 0.82)));
    canvas.drawLine(Offset(w * 0.68, h * 0.64), Offset(w * 0.86, h * 0.64), line(Colors.white.withValues(alpha: 0.5)));
    canvas.restore();
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: dark ? 0.30 : 0.85));
  }

  @override
  bool shouldRepaint(covariant _MarkPaint old) => old.tone != tone || old.dark != dark;
}

/// The door on «تصفح». Nothing at all where the section is not offered.
class KalimaDoor extends StatelessWidget {
  const KalimaDoor({super.key});
  @override
  Widget build(BuildContext context) {
    if (!kKalimaOn) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: SoftCard(
        radius: 26,
        tint: brownOf(context),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const KalimaScreen())),
        child: Row(children: [
          const KalimaMark(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('القرآن الكريم: كلمة في صورة'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.45)),
              Text(tr('غريب القرآن موضَّحًا بالصور، سورةً سورة'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
          FwdIcon(size: 17, color: softInk(context)),
        ]),
      ),
    );
  }
}

/// A picture of the section, brought once and kept: [thumb] where it is one of many on a page.
class KalimaPicture extends StatefulWidget {
  final KalimaItem item;
  final bool thumb;
  const KalimaPicture(this.item, {super.key, this.thumb = false});
  @override
  State<KalimaPicture> createState() => _KalimaPictureState();
}

class _KalimaPictureState extends State<KalimaPicture> {
  late Future<File?> _f = KalimaStore.I.file(widget.item);

  @override
  void didUpdateWidget(covariant KalimaPicture old) {
    super.didUpdateWidget(old);
    if (old.item.id != widget.item.id) _f = KalimaStore.I.file(widget.item);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final tone = brownOf(context);
    // the foot of the picture (its link and credits) is left out of what the app shows; what is shared is whole
    final part = it.strip ? 0.944 : 1.0;
    return AspectRatio(
      aspectRatio: 1 / part,
      child: FutureBuilder<File?>(
        future: _f,
        builder: (context, sn) {
          final file = sn.data;
          if (file == null) {
            final failed = sn.connectionState == ConnectionState.done;
            return ColoredBox(
              color: tone.withValues(alpha: isDark(context) ? 0.16 : 0.08),
              child: Center(
                child: failed
                    ? IconButton(
                        tooltip: tr('أعد المحاولة'),
                        icon: Icon(Sf.refresh_rounded, color: tone),
                        onPressed: () => setState(() => _f = KalimaStore.I.file(it)),
                      )
                    : SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: tone.withValues(alpha: 0.7))),
              ),
            );
          }
          return ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: AspectRatio(
                aspectRatio: 1,
                child: Image.file(file, fit: BoxFit.cover, cacheWidth: widget.thumb ? 420 : null, gaplessPlayback: true, filterQuality: FilterQuality.medium),
              ),
            ),
          );
        },
      ),
    );
  }
}

class KalimaScreen extends StatefulWidget {
  const KalimaScreen({super.key});
  @override
  State<KalimaScreen> createState() => _KalimaScreenState();
}

class _KalimaScreenState extends State<KalimaScreen> {
  String _q = '';

  /// One surah alone, or 0 for all of them.
  int _surah = 0;

  @override
  void initState() {
    super.initState();
    KalimaStore.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _open(List<KalimaItem> list, int i) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KalimaWordScreen(items: list, index: i)));

  Future<void> _pickSurah(Map<int, int> counts) async {
    final s = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Center(child: Text(tr('اختر السورة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ),
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                title: Text(tr('كل السور'), style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(ar(counts.values.fold<int>(0, (a, b) => a + b)), style: TextStyle(color: softInk(ctx))),
                onTap: () => Navigator.pop(ctx, 0),
              ),
              for (final e in counts.entries) ...[
                Divider(height: 1, indent: 16, color: Theme.of(ctx).colorScheme.onSurface.withValues(alpha: 0.08)),
                ListTile(
                  title: Text('${ar(e.key)}. ${tr('سورة')} ${surahName(e.key)}', style: TextStyle(fontWeight: e.key == _surah ? FontWeight.w800 : FontWeight.w500, color: e.key == _surah ? brownOf(ctx) : null)),
                  trailing: Text(ar(e.value), style: TextStyle(color: softInk(ctx))),
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
    if (s != null && mounted) setState(() => _surah = s);
  }

  Widget _tile(List<KalimaItem> list, int i) {
    final it = list[i];
    return Pulse(
      low: 0.97,
      child: GestureDetector(
        onTap: () => _open(list, i),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            KalimaPicture(it, thumb: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.words, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 19, height: 1.7)),
                Text('${surahName(it.s)} • ${tr('الآية')} ${ar(it.a)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: softInk(context))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = KalimaStore.I;
    final soft = softInk(context);
    final brown = brownOf(context);
    final counts = <int, int>{};
    for (final it in st.items) {
      counts[it.s] = (counts[it.s] ?? 0) + 1;
    }
    final want = normalizeAr(_q);
    final shown = [
      for (final it in st.items)
        if ((_surah == 0 || it.s == _surah) && (want.isEmpty || normalizeAr(it.words).contains(want) || normalizeAr(surahName(it.s)).contains(want))) it
    ];
    // the surahs in their order, each with the place its words begin at
    final heads = <int, int>{};
    for (var i = 0; i < shown.length; i++) {
      heads.putIfAbsent(shown[i].s, () => i);
    }
    final starts = heads.values.toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('كلمة في صورة'))),
      body: !st.loaded
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                sliver: SliverList.list(children: [
                  TextField(
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: InputDecoration(
                      hintText: tr('ابحث عن كلمة أو سورة'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // the surah in sight, and the way to another
                  SoftCard(
                    radius: 20,
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    onTap: () => _pickSurah(counts),
                    child: Row(children: [
                      Icon(Sf.menu_book_rounded, size: 20, color: brown),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(_surah == 0 ? tr('كل السور') : '${tr('سورة')} ${surahName(_surah)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                      ),
                      Text('${ar(shown.length)} ${tr('كلمة')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: soft)),
                      const SizedBox(width: 6),
                      FwdIcon(size: 16, color: soft),
                    ]),
                  ),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: Center(child: Text(tr(st.items.isEmpty ? 'تعذّر فتح القائمة.' : 'لا كلمة بهذا الاسم.'), style: TextStyle(color: soft))),
                    ),
                ]),
              ),
              for (var k = 0; k < starts.length; k++) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(26, 20, 26, 8),
                  sliver: SliverToBoxAdapter(
                    child: Row(children: [
                      Expanded(child: Text('${tr('سورة')} ${surahName(shown[starts[k]].s)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: soft))),
                      Text(ar((k + 1 < starts.length ? starts[k + 1] : shown.length) - starts[k]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.74),
                    delegate: SliverChildBuilderDelegate((context, i) => _tile(shown, starts[k] + i), childCount: (k + 1 < starts.length ? starts[k + 1] : shown.length) - starts[k]),
                  ),
                ),
              ],
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 22, 16, barRoom(context) + 24),
                sliver: const SliverToBoxAdapter(child: KalimaCredit()),
              ),
            ]),
    );
  }
}

/// Whose work the pictures are, and the way to their channel: under every page of the section.
class KalimaCredit extends StatelessWidget {
  const KalimaCredit({super.key});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('هذه الصور من مشروع «القرآن الكريم: كلمة في صورة»، وهي عمل أصحابه، ونُشرت هنا بإذنهم. والمشروع مفتوح للجميع بشرط أن يُذكر اسمه.'),
            style: TextStyle(fontSize: 13, height: 1.9, color: soft)),
        const SizedBox(height: 10),
        SoftButton(
          label: tr('قناة المشروع على تيليجرام'),
          icon: Sf.send_rounded,
          soft: true,
          height: 46,
          onTap: () async {
            try {
              await launchUrl(Uri.parse(kKalimaChannel), mode: LaunchMode.externalApplication);
            } catch (_) {}
          },
        ),
      ]),
    );
  }
}

/// One word: its picture, and under it the ayah and its tafsir. A draw to the side goes to the next word.
/// The picture of a word he asked of, under the answer in «اسأل تبيان»: a small card that opens the word's
/// own page. Nothing at all where the picture is not known any more.
class KalimaInTalk extends StatefulWidget {
  final int id;
  const KalimaInTalk(this.id, {super.key});
  @override
  State<KalimaInTalk> createState() => _KalimaInTalkState();
}

class _KalimaInTalkState extends State<KalimaInTalk> {
  @override
  void initState() {
    super.initState();
    if (!KalimaStore.I.loaded) {
      KalimaStore.I.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final it = KalimaStore.I.byId(widget.id);
    if (it == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: cs.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KalimaWordScreen(items: [it], index: 0))),
          child: SizedBox(
            width: 272,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              KalimaPicture(it),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 12, 11),
                child: Row(children: [
                  Expanded(child: Text(tr('من مشروع «القرآن الكريم: كلمة في صورة»'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: soft))),
                  FwdIcon(size: 15, color: soft),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class KalimaWordScreen extends StatefulWidget {
  final List<KalimaItem> items;
  final int index;
  const KalimaWordScreen({super.key, required this.items, required this.index});
  @override
  State<KalimaWordScreen> createState() => _KalimaWordScreenState();
}

class _KalimaWordScreenState extends State<KalimaWordScreen> {
  late final PageController _pc = PageController(initialPage: widget.index);
  late int _i = widget.index;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.items[_i];
    return Scaffold(
      appBar: GlassAppBar(title: Text('${surahName(it.s)} • ${tr('الآية')} ${ar(it.a)}')),
      body: PageView.builder(
        controller: _pc,
        itemCount: widget.items.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (context, i) => _KalimaWord(widget.items[i], key: ValueKey(widget.items[i].id)),
      ),
    );
  }
}

class _KalimaWord extends StatefulWidget {
  final KalimaItem item;
  const _KalimaWord(this.item, {super.key});
  @override
  State<_KalimaWord> createState() => _KalimaWordState();
}

class _KalimaWordState extends State<_KalimaWord> {
  late String _id = AppSettings.I.tafsirId;
  late Future<String> _tafsir = _load();
  bool _busy = false;

  Future<String> _load() async {
    final g = widget.item.g;
    try {
      return await TafsirService.I.get(_id, g);
    } catch (_) {
      // what is inside the app never fails
      for (final b in TafsirService.I.bundledIds) {
        try {
          final t = await TafsirService.I.get(b, g);
          _id = b;
          return t;
        } catch (_) {}
      }
      rethrow;
    }
  }

  String _name() {
    try {
      return TafsirService.I.byId(_id).name;
    } catch (_) {
      return tr('التفسير');
    }
  }

  /// The picture goes out whole, as its owners made it (with their link at its foot), its faces veiled.
  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final it = widget.item;
    try {
      final f = await KalimaStore.I.file(it);
      if (f == null) {
        if (mounted) toast(context, tr('تعذّر إحضار الصورة. تأكد من الإنترنت.'));
      } else {
        final png = f.path.endsWith('.png');
        await Share.shareXFiles([XFile(f.path, mimeType: png ? 'image/png' : 'image/jpeg', name: 'kalima_${it.id}.${png ? 'png' : 'jpg'}')],
            text: '${it.words} • ${tr('سورة')} ${surahName(it.s)}: ${ar(it.a)}\n${tr('من مشروع «القرآن الكريم: كلمة في صورة»')} $kKalimaChannel');
      }
    } catch (_) {
      if (mounted) toast(context, tr('تعذّرت المشاركة'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final q = QuranData.I;
    final ay = q.ayahs[it.g];
    final brown = brownOf(context);
    final soft = softInk(context);
    return ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 5))],
        ),
        child: KalimaPicture(it),
      ),
      const SizedBox(height: 14),
      SoftCard(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(children: [
          Text(it.words, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 26, height: 1.8, color: brown)),
          const SizedBox(height: 4),
          MushafAyah(ay.g, size: 24, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context)),
          const Divider(height: 26),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(_name(), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: brown)),
          ),
          const SizedBox(height: 6),
          FutureBuilder<String>(
            future: _tafsir,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(18), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))));
              }
              if (s.hasError || (s.data ?? '').isEmpty) {
                return Column(children: [
                  Text(tr('تعذّر إحضار التفسير. تأكد من اتصال الشبكة.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
                  TextButton(onPressed: () => setState(() => _tafsir = _load()), child: Text(tr('أعد المحاولة'))),
                ]);
              }
              return Align(alignment: AlignmentDirectional.centerStart, child: SelectableText(s.data!, style: const TextStyle(fontSize: 16.5, height: 1.95)));
            },
          ),
        ]),
      ),
      const SizedBox(height: 14),
      SoftButton(label: tr(_busy ? 'جارٍ التجهيز…' : 'مشاركة الصورة'), icon: Sf.ios_share_rounded, onTap: _busy ? null : _share),
      const SizedBox(height: 10),
      SoftButton(label: tr('افتحها في المصحف'), icon: Sf.menu_book_rounded, soft: true, onTap: () => MushafScreen.open(context, ay.page, flashG: ay.g)),
      const SizedBox(height: 16),
      const KalimaCredit(),
    ]);
  }
}
