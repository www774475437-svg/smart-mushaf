import 'dart:typed_data';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../services/promo.dart';
import '../services/settings.dart';
import '../services/support.dart';
import 'about_screen.dart' show ShareAppScreen, SprigMark;
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'page_route.dart';

/// 10,893.
String _k(int n) {
  final s = '$n', b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Dollars after Arabic words keep their sign before the number.
String _usd(int d) => '\u200E\$${_k(d)}';

Widget _head(BuildContext context, String t, {String sub = ''}) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 24, 6, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(t), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: brownOf(context))),
        if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6))),
      ]),
    );

/// «ادعم التطبيق»: the amounts, then what the app does for people in true numbers, the pictures the developer put
/// there, and what the support is spent on.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _name = TextEditingController();
  final pay = SupportPay.I, store = SupportStore.I;
  int _sum = 10;

  @override
  void initState() {
    super.initState();
    pay.addListener(_heard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      store.watch();
      pay.rest();
      pay.load();
    });
    SupportPay.lastName().then((v) {
      if (mounted && _name.text.isEmpty) _name.text = v;
    });
  }

  @override
  void dispose() {
    pay.removeListener(_heard);
    _name.dispose();
    super.dispose();
  }

  PayStep _was = PayStep.idle;
  void _heard() {
    if (!mounted) return;
    final s = pay.step;
    if (s == _was) return;
    _was = s;
    if (s == PayStep.done) {
      _thanks(pay.made);
      pay.rest();
    } else if (s == PayStep.failed) {
      toast(context, tr('لم يتم الدفع. حاول مرة أخرى.'));
      pay.rest();
    } else if (s == PayStep.waiting) {
      toast(context, tr('طلبك عند المتجر، ويتم حين تكتمل الموافقة عليه.'));
      pay.rest();
    }
  }

  void _thanks(int d) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SprigMark(size: 84),
              const SizedBox(height: 14),
              Text(tr('جزاك الله خيرًا وبارك فيك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.5)),
              const SizedBox(height: 8),
              Text('${tr('وصل دعمك')} \u2066${pay.price(d)}\u2069. ${tr('نسأل الله أن يتقبّل منك وينفع بك.')}',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, height: 1.8, color: softInk(ctx))),
              const SizedBox(height: 20),
              SizedBox(width: double.infinity, child: SoftButton(label: tr('تم'), onTap: () => Navigator.of(ctx).pop())),
            ]),
          ),
        ),
      );

  Future<void> _other() async {
    final d = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('مبلغ آخر'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(tr('هذه المبالغ التي يقبلها المتجر.'), style: TextStyle(fontSize: 13, color: softInk(ctx))),
            const SizedBox(height: 16),
            _grid([for (final d in kSupportMore) if (!pay.ready || pay.has(d)) _amount(ctx, d, on: d == _sum, onTap: () => Navigator.of(ctx).pop(d))], 4),
          ]),
        ),
      ),
    );
    if (d != null && mounted) setState(() => _sum = d);
  }

  Widget _grid(List<Widget> l, int cols) => LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 10 * (cols - 1)) / cols - 0.01;
        return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in l) SizedBox(width: w, child: t)]);
      });

  Widget _amount(BuildContext context, int d, {required bool on, required VoidCallback onTap}) => _Pick(on: on, onTap: onTap, label: pay.price(d));

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('ادعم التطبيق'))),
      body: ListenableBuilder(
        listenable: Listenable.merge([pay, store]),
        builder: (context, _) {
          final more = kSupportMore.contains(_sum);
          return ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
            SoftCard(
              radius: 26,
              tint: kGold,
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              child: Column(children: [
                const SprigMark(size: 76),
                const SizedBox(height: 12),
                Text(tr(store.line), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.7)),
                const SizedBox(height: 6),
                Text(tr('التطبيق مجاني كله، والدعم اختياري ولا يفتح ميزة.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: soft, height: 1.7)),
              ]),
            ),
            _head(context, 'اختر المبلغ'),
            if (pay.closed)
              SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Column(children: [
                  Text(tr('لم يُفتح المتجر على هذا الهاتف الآن. تأكد من الإنترنت، ومن دخولك إلى حسابك في المتجر.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.8, color: soft)),
                  const SizedBox(height: 14),
                  SoftButton(label: tr('أعد المحاولة'), soft: true, height: 46, onTap: pay.load),
                ]),
              )
            else ...[
              _grid([
                for (final d in kSupportMain) _amount(context, d, on: d == _sum, onTap: () => setState(() => _sum = d)),
                _Pick(on: more, onTap: _other, label: more ? pay.price(_sum) : tr('مبلغ آخر')),
              ], 4),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                maxLength: 36,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(hintText: tr('اسمك (اختياري)'), helperText: tr('يراه المطوّر وحده'), counterText: '', prefixIcon: const Icon(Sf.person_outline_rounded)),
              ),
              const SizedBox(height: 14),
              SoftButton(
                label: pay.step == PayStep.busy || !pay.ready ? tr('لحظة…') : '${tr('ادعم بمبلغ')} \u2066${pay.price(_sum)}\u2069',
                icon: Sf.volunteer_activism_rounded,
                onTap: pay.step == PayStep.busy || !pay.ready ? null : () => pay.has(_sum) ? pay.give(_sum, _name.text) : toast(context, tr('هذا المبلغ غير متاح في متجرك، اختر غيره.')),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: Text(tr('يُدفع مرة واحدة بلا اشتراك، من حسابك في متجر هاتفك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
              ),
            ],
            ..._numbers(context),
            if (store.pics.isNotEmpty) ...[
              _head(context, 'صور من الإعلانات'),
              SupportPics(store.pics),
            ],
            _head(context, 'أين يذهب الدعم؟'),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(children: [
                Text(tr(store.about), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, height: 1.9)),
                Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Container(height: 0.6, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12))),
                Text(tr('«مَن دَلَّ على خيرٍ فله مثلُ أجرِ فاعلِه»'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.8)),
                Text(tr('رواه مسلم'), style: TextStyle(fontSize: 12.5, color: soft)),
                const SizedBox(height: 14),
                Text(tr('ومن لم يستطع فلينشر التطبيق، فهو من الدلالة على الخير.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: soft, height: 1.7)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SoftButton(label: tr('شارك التطبيق'), icon: Sf.ios_share_rounded, soft: true, height: 48, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShareAppScreen()))),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  List<Widget> _numbers(BuildContext context) {
    final n = store.nums;
    if (n.people < 1) return const [];
    final one = n.day > 0;
    final when = one ? '${tr('في يوم واحد')}: ${supportDay(n.day)}' : '${tr('منذ بدء العدّ إلى')} ${supportDay(n.at ~/ 86400000)}';
    Widget tile(IconData i, int v, String label) => SoftCard(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 22, color: brownOf(context)),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text(_k(v), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25))),
            Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: softInk(context))),
          ]),
        );
    return [
      _head(context, 'التطبيق في أرقام', sub: when),
      _grid([
        tile(Sf.groups_rounded, n.people, one ? 'فتحوا التطبيق' : 'يستعملون التطبيق'),
        tile(Sf.menu_book_rounded, n.read, 'دقيقة قراءة'),
        tile(Sf.headphones_rounded, n.listen, 'دقيقة استماع'),
        if (n.recite > 0) tile(Sf.record_voice_over_rounded, n.recite, 'مرة تسميع'),
      ], 2),
    ];
  }
}

/// One amount: a card pressed once; the chosen one wears the app's brown.
class _Pick extends StatelessWidget {
  final bool on;
  final String label;
  final VoidCallback onTap;
  const _Pick({required this.on, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context), cs = Theme.of(context).colorScheme;
    final ink = on ? (ThemeData.estimateBrightnessForColor(brown) == Brightness.dark ? Colors.white : Colors.black) : cs.onSurface;
    return Semantics(
      button: true,
      selected: on,
      child: Pulse(
        child: Material(
          color: on ? brown : cs.surface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 60,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink))),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pictures in a row that is drawn sideways, each as it was taken, with its line under it. One pressed fills
/// the screen; a film plays only when it is pressed.
class SupportPics extends StatelessWidget {
  final List<SupportPic> pics;
  const SupportPics(this.pics, {super.key});

  static Future<void> open(BuildContext context, SupportPic p) async {
    if (!p.film) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PicScreen(p)));
      return;
    }
    final u = Uri.tryParse(p.link);
    if (u == null || u.scheme != 'https') return;
    if (RegExp(r'\.(mp4|m4v|mov)$', caseSensitive: false).hasMatch(u.path)) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FilmScreen(p)));
    } else {
      try {
        await launchUrl(u, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return SizedBox(
      height: 392,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: pics.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final p = pics[i];
          return SizedBox(
            width: 158,
            child: Column(children: [
              GestureDetector(
                onTap: () => open(context, p),
                child: Container(
                  height: 338,
                  width: 158,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: p.film
                      ? Center(child: Icon(Sf.play_circle_fill_rounded, size: 56, color: brownOf(context)))
                      : SupportPicture(p, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(child: Text(tr(p.cap), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.5, color: soft))),
            ]),
          );
        },
      ),
    );
  }
}

/// A picture of the row, from inside the app or as he added it.
class SupportPicture extends StatelessWidget {
  final SupportPic p;
  final BoxFit fit;
  const SupportPicture(this.p, {super.key, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) {
    if (p.asset.isNotEmpty) return Image.asset(p.asset, fit: fit, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink());
    return FutureBuilder<Uint8List?>(
      future: SupportStore.I.bytesOf(p),
      builder: (context, s) => s.data != null
          ? Image.memory(s.data!, fit: fit, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink())
          : Center(
              child: s.connectionState == ConnectionState.done
                  ? Icon(Sf.image_outlined, size: 30, color: softInk(context))
                  : const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.2))),
    );
  }
}

class _PicScreen extends StatelessWidget {
  final SupportPic p;
  const _PicScreen(this.p);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('صور من الإعلانات'))),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: barRoom(context)),
            child: Column(children: [
              Expanded(child: InteractiveViewer(maxScale: 5, child: Center(child: SupportPicture(p, fit: BoxFit.contain)))),
              if (p.cap.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 6), child: Text(tr(p.cap), textAlign: TextAlign.center, style: const TextStyle(height: 1.6))),
            ]),
          ),
        ),
      );
}

class _FilmScreen extends StatefulWidget {
  final SupportPic p;
  const _FilmScreen(this.p);
  @override
  State<_FilmScreen> createState() => _FilmScreenState();
}

class _FilmScreenState extends State<_FilmScreen> {
  VideoPlayerController? _c;
  bool _ready = false, _bad = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final c = _c = VideoPlayerController.networkUrl(Uri.parse(widget.p.link));
      await c.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('فيديو'))),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context)),
          child: Column(children: [
            Expanded(
              child: Center(
                child: _bad
                    ? Text(tr('تعذّر تشغيل الفيديو. تأكد من الإنترنت.'), style: TextStyle(color: softInk(context)))
                    : !_ready || c == null
                        ? const CircularProgressIndicator(strokeWidth: 2.6)
                        : AspectRatio(
                            aspectRatio: c.value.aspectRatio > 0 ? c.value.aspectRatio : 9 / 16,
                            child: GestureDetector(
                              onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
                              child: ClipRRect(borderRadius: BorderRadius.circular(22), child: VideoPlayer(c)),
                            ),
                          ),
              ),
            ),
            if (_ready && c != null) Padding(padding: const EdgeInsets.only(top: 10), child: VideoProgressIndicator(c, allowScrubbing: true, colors: VideoProgressColors(playedColor: brownOf(context)))),
            if (widget.p.cap.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(tr(widget.p.cap), textAlign: TextAlign.center, style: const TextStyle(height: 1.6))),
          ]),
        ),
      ),
    );
  }
}

// ======================================================================= the developer's own page

/// «ادعم التطبيق» in the developer's box: who gave and how much, the words of the page, its pictures and films, and
/// whether it is shown.
class SupportDevScreen extends StatefulWidget {
  const SupportDevScreen({super.key});
  @override
  State<SupportDevScreen> createState() => _SupportDevScreenState();
}

class _SupportDevScreenState extends State<SupportDevScreen> {
  final s = SupportStore.I;
  late final _line = TextEditingController(text: s.line), _about = TextEditingController(text: s.about);
  List<Gift>? _l;
  bool _bad = false, _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      s.watch();
      PromoStore.I.watch();
      s.freshNums();
      _load();
    });
  }

  @override
  void dispose() {
    _line.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final l = await Gift.all();
      if (!mounted) return;
      setState(() {
        _l = l;
        _bad = false;
      });
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
  }

  Future<void> _do(Future<bool> Function() f, {String ok = 'حُفظ'}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await f();
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, tr(r ? ok : 'تعذّر الحفظ، تأكد من الإنترنت'));
  }

  Future<String?> _ask(String title, {String initial = '', String hint = ''}) async {
    final c = TextEditingController(text: initial);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(title)),
        content: TextField(controller: c, autofocus: true, maxLines: 3, minLines: 1, decoration: InputDecoration(hintText: tr(hint))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(tr('حفظ'))),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    return v;
  }

  Future<void> _addPic() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, maxHeight: 2200, imageQuality: 78);
    if (x == null) return;
    final b = await x.readAsBytes();
    if (!mounted) return;
    if (b.length > 900 * 1024) {
      toast(context, tr('الصورة كبيرة جدًّا، اختر أصغر منها'));
      return;
    }
    final cap = await _ask('سطر تحت الصورة', hint: 'اكتبه أو اتركه فارغًا');
    if (cap == null) return;
    await _do(() => s.addPic(b, cap), ok: 'أُضيفت الصورة');
  }

  Future<void> _addFilm() async {
    final link = await _ask('رابط الفيديو', hint: 'https://');
    if (link == null || link.isEmpty || !mounted) return;
    if (Uri.tryParse(link)?.scheme != 'https') {
      toast(context, tr('اكتب رابطًا يبدأ بـ https'));
      return;
    }
    final cap = await _ask('سطر تحت الفيديو', hint: 'اكتبه أو اتركه فارغًا');
    if (cap == null) return;
    await _do(() => s.addFilm(link, cap), ok: 'أُضيف الفيديو');
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('ادعم التطبيق')), actions: [IconButton(tooltip: tr('تحديث'), icon: const Icon(Sf.refresh_rounded), onPressed: _load)]),
      body: ListenableBuilder(
        listenable: Listenable.merge([s, PromoStore.I]),
        builder: (context, _) => ListView(padding: EdgeInsets.fromLTRB(0, 8, 0, barRoom(context) + 24), children: [
          ..._gifts(context),
          GroupCard(title: tr('الإظهار'), children: [
            SwitchListTile(title: Text(tr('ظاهر للجميع')), subtitle: Text(tr('في الإعدادات و«المزيد»')), value: s.on, onChanged: _busy ? null : (v) => _do(() => s.save({'on': v}))),
            SwitchListTile(
                title: Text(tr('بطاقته في أعلى «تصفح»')),
                subtitle: Text(tr('مع البطاقات المتحركة')),
                value: PromoStore.I.cardOn('support'),
                onChanged: _busy ? null : (v) => _do(() => PromoStore.I.showCard('support', v))),
            GroupTile(icon: Sf.visibility_outlined, color: const Color(0xFF2F6C8A), title: tr('كما يراها القارئ'), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportScreen()))),
          ]),
          GroupCard(title: tr('الكلام'), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(controller: _line, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: tr('السطر الأول'))),
                const SizedBox(height: 12),
                TextField(controller: _about, minLines: 3, maxLines: 8, decoration: InputDecoration(labelText: tr('أين يذهب الدعم؟'))),
                const SizedBox(height: 12),
                SoftButton(label: tr(_busy ? 'لحظة…' : 'حفظ الكلام'), height: 48, onTap: _busy ? null : () => _do(() => s.save({'line': _line.text.trim(), 'about': _about.text.trim()}))),
                const SizedBox(height: 8),
                Text(tr('لا تكتب «تبرّع» ولا «صدقة»: لا يقبلها المتجران إلا من جمعية خيرية مسجّلة، وقد يُرفض التطبيق بسببها.'), style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
              ]),
            ),
          ]),
          GroupCard(title: tr('الصور والفيديو'), children: [
            for (final (i, p) in s.pics.indexed)
              ListTile(
                contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                leading: SizedBox(width: 34, height: 60, child: p.film ? Icon(Sf.play_circle_fill_rounded, color: brownOf(context)) : ClipRRect(borderRadius: BorderRadius.circular(6), child: SupportPicture(p))),
                title: Text(p.cap.isEmpty ? tr('بلا سطر') : tr(p.cap), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.5)),
                onTap: () => SupportPics.open(context, p),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (i > 0)
                    IconButton(tooltip: tr('قدّمها'), icon: const Icon(Sf.arrow_upward_rounded, size: 20), onPressed: _busy ? null : () => _do(() => s.setPics([for (final (k, x) in s.pics.indexed) k == i - 1 ? p : (k == i ? s.pics[i - 1] : x)]))),
                  IconButton(
                      tooltip: tr('عدّل السطر'),
                      icon: const Icon(Sf.edit_outlined, size: 20),
                      onPressed: _busy
                          ? null
                          : () async {
                              final v = await _ask('السطر الذي تحتها', initial: p.cap);
                              if (v != null) _do(() => s.setPics([for (final x in s.pics) x.id == p.id ? p.said(v) : x]));
                            }),
                  IconButton(tooltip: tr('حذف'), icon: const Icon(Sf.delete_outline_rounded, size: 20), onPressed: _busy ? null : () => _remove(p)),
                ]),
              ),
            GroupTile(icon: Sf.image_outlined, color: const Color(0xFF2E7D5B), title: tr('أضف صورة'), subtitle: tr('من صور هاتفك، كما هي'), onTap: _busy ? null : _addPic),
            GroupTile(icon: Sf.movie_creation_rounded, color: const Color(0xFF8A5E24), title: tr('أضف فيديو'), subtitle: tr('برابطه: يوتيوب أو تيليجرام أو ملف mp4'), onTap: _busy ? null : _addFilm),
          ]),
        ]),
      ),
    );
  }

  Future<void> _remove(SupportPic p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف')),
        content: Text(tr('تُحذف من الصفحة عند الجميع.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف'))),
        ],
      ),
    );
    if (sure == true) await _do(() => s.setPics([for (final x in s.pics) if (x.id != p.id) x]), ok: 'حُذفت');
  }

  List<Widget> _gifts(BuildContext context) {
    final soft = softInk(context);
    final l = _l;
    if (l == null) {
      return [
        Padding(
          padding: const EdgeInsets.all(26),
          child: _bad
              ? Text(tr('تعذّر إحضار قائمة الداعمين. تأكد من الإنترنت، ومن نشر قاعدة «الدعم» في Firebase.'), textAlign: TextAlign.center, style: TextStyle(height: 1.8, color: soft))
              : const Center(child: CircularProgressIndicator(strokeWidth: 2.6)),
        ),
      ];
    }
    final real = [for (final g in l) if (!g.trial) g];
    final now = DateTime.now();
    final month = [
      for (final g in real)
        if (DateTime.fromMillisecondsSinceEpoch(g.at) case final t when t.year == now.year && t.month == now.month) g
    ];
    int sum(List<Gift> x) => x.fold(0, (a, g) => a + g.dollars);
    Widget tile(String v, String label) => Expanded(
          child: SoftCard(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25))),
              Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: soft)),
            ]),
          ),
        );
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(children: [
          tile(_usd(sum(real)), 'المجموع'),
          const SizedBox(width: 10),
          tile(_k(real.length), 'مرات الدعم'),
          const SizedBox(width: 10),
          tile(_usd(sum(month)), 'هذا الشهر'),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
        child: Text(tr('المبالغ قبل نصيب المتجر والضريبة. والذي يصلك فعلًا تراه في حسابك عند Apple وGoogle.'), style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
      ),
      GroupCard(title: tr('من دعم وكم'), children: [
        if (l.isEmpty) Padding(padding: const EdgeInsets.all(22), child: Text(tr('لم يدعم أحد بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft))),
        for (final g in l) _GiftRow(g),
      ]),
    ];
  }
}

class _GiftRow extends StatelessWidget {
  final Gift g;
  const _GiftRow(this.g);
  @override
  Widget build(BuildContext context) {
    final t = DateTime.fromMillisecondsSinceEpoch(g.at);
    final soft = softInk(context);
    return ListTile(
      title: Text(g.name.isEmpty ? tr('قارئ بلا اسم') : g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${t.day}/${t.month}/${t.year} • ${tr(g.os == 'ios' ? 'آيفون' : 'أندرويد')}${g.trial ? ' • ${tr('تجربة، بلا مال')}' : ''}', style: TextStyle(fontSize: 12.5, color: soft)),
      trailing: Text(_usd(g.dollars), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: g.trial ? soft : brownOf(context))),
    );
  }
}
