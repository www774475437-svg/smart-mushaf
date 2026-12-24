import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/majlis_store.dart' show kSite;
import '../services/promo.dart';
import '../services/refs.dart';
import '../services/settings.dart';
import 'account.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'page_route.dart';

/// Those who take part in the contest, as everyone sees them: a name and a land, nothing else. What
/// the developer needs to reach a winner goes to him alone, by a message.
class UmrahPeople {
  /// Names laid in by hand, for the pictures taken of the app's pages.
  static List<(String, String)>? peek;

  static Stream<List<(String, String)>> watch() {
    final p = peek;
    if (p != null) return Stream.value(p);
    try {
      return FirebaseFirestore.instance.collection('umrah').orderBy('at', descending: true).limit(60).snapshots().map((q) {
        final l = [for (final d in q.docs) ('${d.data()['n'] ?? ''}'.trim(), '${d.data()['c'] ?? ''}'.trim())]..removeWhere((e) => e.$1.isEmpty);
        // not a ranking: they pass in no order of merit
        l.shuffle(math.Random(DateTime.now().day));
        return l;
      }).handleError((_) {});
    } catch (_) {
      return const Stream.empty();
    }
  }

  static Future<void> add(String name, String land) async {
    try {
      if (!Cloud.I.signedIn) return;
      await FirebaseFirestore.instance.collection('umrah').doc(Cloud.I.uid).set({'n': name, 'c': land, 'at': DateTime.now().millisecondsSinceEpoch});
    } catch (_) {}
  }
}

/// «مسابقة العمرة»: the page behind the developer's card at the head of «تصفح». At its head stands the
/// reader's own card of taking part, made as the cloth of the Kaaba is made (black, its gold belt, its
/// door), set in a niche of stone; it leans under the finger. Under it, on a sheet of the page's own
/// face: what came of his link, the ways of sharing, the steps of sharing, those who take part passing
/// one after another, his registration, and the conditions the developer wrote.
class UmrahScreen extends StatefulWidget {
  const UmrahScreen({super.key});
  @override
  State<UmrahScreen> createState() => _UmrahScreenState();
}

class _UmrahScreenState extends State<UmrahScreen> {
  final _name = TextEditingController();
  final _land = TextEditingController();
  final _reach = TextEditingController();
  final _formKey = GlobalKey();
  String _code = '';
  (int, int)? _count;
  bool _loading = true, _busy = false, _done = false;
  String _as = '';

  @override
  void initState() {
    super.initState();
    Cloud.I.addListener(_again);
    PromoStore.I.addListener(_again);
    _load();
  }

  @override
  void dispose() {
    Cloud.I.removeListener(_again);
    PromoStore.I.removeListener(_again);
    _name.dispose();
    _land.dispose();
    _reach.dispose();
    super.dispose();
  }

  void _again() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final c = await Refs.code();
    if (!mounted) return;
    setState(() {
      _code = c;
      _as = p.getString('umrahName') ?? '';
      _done = _as.isNotEmpty;
    });
    final n = await Refs.mine();
    if (!mounted) return;
    setState(() {
      _count = n;
      _loading = false;
    });
  }

  String get _link => '${kSite}go.html${_code.isEmpty ? '' : '?r=$_code'}';
  String get _words => 'تطبيق «تبيان القرآن»: مصحف وتسميع وتفاسير وأذكار، بلا إعلانات.';

  void _share() => Share.share('$_words\n$_link');

  /// Straight to where most of the sharing happens, the words and the link already written.
  void _to(String where) {
    final t = Uri.encodeComponent('$_words\n$_link');
    final u = where == 'wa' ? 'https://wa.me/?text=$t' : 'https://t.me/share/url?url=${Uri.encodeComponent(_link)}&text=${Uri.encodeComponent(_words)}';
    launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication).catchError((_) => false);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (mounted) toast(context, tr('تم النسخ'));
  }

  Future<void> _register() async {
    final name = _name.text.trim(), land = _land.text.trim(), reach = _reach.text.trim();
    if (name.length < 3) return toast(context, tr('اكتب اسمك'));
    if (land.isEmpty) return toast(context, tr('اكتب بلدك'));
    if (reach.length < 5) return toast(context, tr('اكتب رقمًا أو وسيلة نتواصل بها معك إن فزت'));
    if (!Cloud.I.signedIn) return toast(context, tr('ادخل بحسابك أولًا'));
    setState(() => _busy = true);
    final err = await Cloud.I.dmSend(Cloud.I.uid, 'تسجيل في مسابقة العمرة\nالاسم: $name\nالبلد: $land\nللتواصل: $reach\nرمز رابطه: $_code');
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      return toast(context, tr(err));
    }
    await UmrahPeople.add(name, land);
    final p = await SharedPreferences.getInstance();
    await p.setString('umrahName', name);
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = false;
      _done = true;
      _as = name;
    });
  }

  void _toForm() {
    final c = _formKey.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic, alignment: 0.1);
  }

  /// The steps of sharing: each a number of people reached through his link.
  static const _marks = [1, 5, 10, 25, 50, 100];

  /// One way of sharing: a round button of the app's own make, its word under it.
  Widget _way(IconData icon, String label, VoidCallback f) => Expanded(
        child: Pulse(
          low: 0.92,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark(context) ? Colors.white.withValues(alpha: 0.08) : Colors.white,
                  border: Border.all(color: brownOf(context).withValues(alpha: 0.10)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 12, offset: const Offset(0, 5))],
                ),
                child: Icon(icon, color: isDark(context) ? Colors.white : const Color(0xFF1F1B14), size: 23),
              ),
              const SizedBox(height: 7),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: softInk(context))),
            ]),
          ),
        ),
      );

  /// How far his sharing has gone: the people who opened his link against the next step.
  Widget _progress() {
    final brown = brownOf(context);
    final n = _count?.$1 ?? 0;
    final next = _marks.firstWhere((m) => m > n, orElse: () => _marks.last);
    final prev = _marks.lastWhere((m) => m <= n, orElse: () => 0);
    final t = next == prev ? 1.0 : ((n - prev) / (next - prev)).clamp(0.0, 1.0);
    final at = _marks.where((m) => m <= n).length;
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: brown, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text('${tr('درجة النشر')} ${ar(at)} ${tr('من')} ${ar(_marks.length)}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))),
          Text(n >= _marks.last ? tr('بلغتَ أعلى درجة') : '${tr('بقي')} ${ar(next - n)} ${tr('لتبلغ')} ${ar(next)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
        ]),
        const SizedBox(height: 11),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Stack(children: [
            Container(height: 5, color: brown.withValues(alpha: 0.12)),
            FractionallySizedBox(widthFactor: _loading ? 0 : math.max(t, n > 0 ? 0.04 : 0.0), child: Container(height: 5, color: brown)),
          ]),
        ),
      ]),
    );
  }

  Widget _step(int n, String title, String text) {
    final brown = brownOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: brown.withValues(alpha: 0.13)),
          child: Text(ar(n), style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.2)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text(text, style: TextStyle(fontSize: 13, height: 1.7, color: softInk(context))),
          ]),
        ),
      ]),
    );
  }

  Widget _field(TextEditingController c, String label, {TextInputType? type, int max = 40}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: type,
          maxLength: max,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: tr(label), counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ad = PromoStore.I;
    final soft = softInk(context);
    final brown = brownOf(context);
    final face = Theme.of(context).scaffoldBackgroundColor;
    final title = ad.title.trim().isEmpty ? tr('مسابقة العمرة') : ad.title.trim();
    final w = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    final nicheH = math.min(w * 1.02, 440.0) + top;
    final days = ad.daysLeft;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0),
      body: ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 24), children: [
        // the niche of stone, and in it his card
        SizedBox(
          height: nicheH,
          child: Stack(fit: StackFit.expand, children: [
            CustomPaint(painter: _Niche(isDark(context), top)),
            Padding(
              padding: EdgeInsets.only(top: top + 64, bottom: 54),
              child: Center(
                child: _Tilt(
                  child: KiswahCard(
                    width: math.min(w * 0.74, 330),
                    name: _done ? _as : tr('اسمك هنا'),
                    code: _code.toUpperCase(),
                    faint: !_done,
                  ),
                ),
              ),
            ),
          ]),
        ),
        // the sheet over the foot of the niche
        Transform.translate(
          offset: const Offset(0, -30),
          child: Container(
            decoration: BoxDecoration(
              color: face,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 24, offset: const Offset(0, -8))],
            ),
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.5))),
                    if (days != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(color: brown.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(14)),
                        child: Text(days > 0 ? '${tr('بقي')} ${ar(days)} ${tr('يومًا')}' : tr('انتهت المسابقة'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                      ),
                  ]),
                  if (ad.text.trim().isNotEmpty) Text(ad.text.trim(), style: TextStyle(color: soft, fontSize: 14, height: 1.8)),
                  const SizedBox(height: 16),
                  // what came of his link, said large
                  Text(tr('فتحوا رابطك'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(_loading ? ' ' : (_count == null ? '-' : ar(_count!.$1)), style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: -1)),
                    const SizedBox(width: 12),
                    if (!_loading && _count != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Text('${tr('وانضمّ')} ${ar(_count!.$2)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: soft)),
                      ),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              Row(children: [
                _way(Sf.question_answer_rounded, tr('واتساب'), () => _to('wa')),
                _way(Sf.send_rounded, tr('تيليجرام'), () => _to('tg')),
                _way(Sf.copy_rounded, tr('نسخ الرابط'), _copy),
                _way(Sf.ios_share_rounded, tr('غير ذلك'), _share),
              ]),
              const SizedBox(height: 18),
              if (!_done) ...[
                GoldButton(label: tr('سجّل مشاركتك'), icon: Sf.check_rounded, onTap: _toForm),
                const SizedBox(height: 12),
              ],
              _progress(),
              const SizedBox(height: 12),
              const _People(),
              const SizedBox(height: 12),
              // his registration
              if (!_done)
                SoftCard(
                  key: _formKey,
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(tr('سجّل مشاركتك'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
                    Text(tr('يظهر اسمك وبلدك بين المشاركين، ووسيلة التواصل تصل إلى مطوّر التطبيق وحده.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                    const SizedBox(height: 12),
                    _field(_name, 'الاسم'),
                    _field(_land, 'البلد'),
                    _field(_reach, 'رقم الهاتف أو وسيلة التواصل', type: TextInputType.phone, max: 30),
                    const SizedBox(height: 4),
                    if (!Cloud.I.signedIn)
                      SoftButton(
                          label: tr('ادخل بحسابك لتسجّل'),
                          icon: Sf.person_outline_rounded,
                          soft: true,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen())))
                    else
                      SoftButton(label: tr(_busy ? 'جارٍ التسجيل…' : 'سجّل مشاركتي'), icon: Sf.check_rounded, onTap: _busy ? null : _register),
                  ]),
                ),
              if (!_done) const SizedBox(height: 12),
              SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('كيف تشارك'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
                  _step(1, tr('سجّل اسمك'), tr('مرة واحدة، فتُكتب البطاقة باسمك.')),
                  _step(2, tr('انشر رابطك'), tr('لك رابط خاص بك يفتح صفحة التطبيق في متجر كل هاتف.')),
                  _step(3, tr('يُحسب لك كل من جاء عن طريقك'), tr('ويظهر عددهم هنا، ولك مثل أجر من قرأ بسببك بإذن الله.')),
                ]),
              ),
              if (ad.terms.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                SoftCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('شروط المسابقة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
                    const SizedBox(height: 6),
                    Text(ad.terms.trim(), style: const TextStyle(fontSize: 14, height: 1.9)),
                  ]),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                child: Text(tr('هذه المسابقة من مطوّر التطبيق وحده، وليست Apple ولا Google طرفًا فيها ولا راعية لها.'),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: soft, height: 1.7)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Those who take part, passing one after another: three names in sight, the next rising from below.
class _People extends StatefulWidget {
  const _People();
  @override
  State<_People> createState() => _PeopleState();
}

class _PeopleState extends State<_People> with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  StreamSubscription<List<(String, String)>>? _sub;
  List<(String, String)> _l = const [];
  int _i = 0;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _sub = UmrahPeople.watch().listen((l) {
      if (!mounted) return;
      setState(() => _l = l);
      if (l.length > 3 && !_beat.isAnimating) _beat.repeat();
    }, onError: (_) {});
    _beat.addListener(() {
      // each time the beat comes round, the names move up by one
      if (_beat.value < _last && mounted) setState(() => _i = (_i + 1) % math.max(1, _l.length));
      _last = _beat.value;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _beat.dispose();
    super.dispose();
  }

  Widget _row((String, String) e) {
    final brown = brownOf(context);
    final first = e.$1.characters.isEmpty ? '' : e.$1.characters.first;
    return SizedBox(
      height: 46,
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: brown.withValues(alpha: 0.12)),
          child: Text(first, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: brown, height: 1.2)),
        ),
        const SizedBox(width: 11),
        Expanded(child: Text(e.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
        if (e.$2.isNotEmpty) Text(e.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: softInk(context))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final n = _l.length;
    final shown = n <= 3 ? _l : [for (var k = 0; k < 3; k++) _l[(_i + k) % n]];
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: brownOf(context), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('المشاركون'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))),
          if (n > 0) Text(n >= 60 ? '+${ar(60)}' : ar(n), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
        ]),
        const SizedBox(height: 6),
        if (n == 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
            child: Text(tr('كن أول المشاركين: سجّل اسمك فيظهر هنا.'), style: TextStyle(fontSize: 13, height: 1.7, color: soft)),
          )
        else
          ClipRect(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 520),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
              transitionBuilder: (child, a) {
                // the coming names rise from below, the leaving ones go up
                final coming = child.key == ValueKey(_i);
                return SlideTransition(
                  position: Tween<Offset>(begin: Offset(0, coming ? 0.34 : -0.34), end: Offset.zero).animate(a),
                  child: FadeTransition(opacity: a, child: child),
                );
              },
              child: Column(key: ValueKey(_i), mainAxisSize: MainAxisSize.min, children: [for (final e in shown) _row(e)]),
            ),
          ),
      ]),
    );
  }
}

/// Lets what it holds lean under the finger as a card held in the hand does, and come back when let
/// go; a slow breath keeps it alive when left alone.
class _Tilt extends StatefulWidget {
  final Widget child;
  const _Tilt({required this.child});
  @override
  State<_Tilt> createState() => _TiltState();
}

class _TiltState extends State<_Tilt> with TickerProviderStateMixin {
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();
  double _x = 0, _y = 0, _x0 = 0, _y0 = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _back.addListener(() {
      final t = Curves.elasticOut.transform(_back.value);
      setState(() {
        _x = _x0 * (1 - t);
        _y = _y0 * (1 - t);
      });
    });
  }

  @override
  void dispose() {
    _back.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onPanStart: (_) {
          _back.stop();
          _held = true;
        },
        onPanUpdate: (d) => setState(() {
          _y = (_y + d.delta.dx * 0.008).clamp(-0.55, 0.55);
          _x = (_x - d.delta.dy * 0.008).clamp(-0.45, 0.45);
        }),
        onPanEnd: (_) {
          _held = false;
          _x0 = _x;
          _y0 = _y;
          _back.forward(from: 0);
        },
        onPanCancel: () {
          _held = false;
          _x0 = _x;
          _y0 = _y;
          _back.forward(from: 0);
        },
        child: AnimatedBuilder(
          animation: _breath,
          child: widget.child,
          builder: (context, child) {
            final b = _held ? 0.0 : math.sin(_breath.value * 2 * math.pi);
            final rx = _x + b * 0.025, ry = _y + math.cos(_breath.value * 2 * math.pi) * (_held ? 0 : 0.045) - 0.06;
            return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              // its shadow on the wall behind, moving against the lean
              Transform.translate(
                offset: Offset(-ry * 46, 26 + rx * 30),
                child: Opacity(
                  opacity: 0.55,
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0013)
                        ..rotateX(rx)
                        ..rotateY(ry),
                      child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x99000000), BlendMode.srcIn), child: child),
                    ),
                  ),
                ),
              ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0013)
                  ..rotateX(rx)
                  ..rotateY(ry)
                  ..rotateZ(-0.035),
                child: child,
              ),
            ]);
          },
        ),
      );
}

/// The card of taking part, made as the cloth of the Kaaba is made: black woven silk, the gold belt
/// round its upper part with its panels and roundels, and the door in gold at its side; the reader's
/// name and the number of his taking part are written on it.
class KiswahCard extends StatelessWidget {
  final double width;
  final String name, code;

  /// No name yet: the place of the name is written faintly.
  final bool faint;
  const KiswahCard({super.key, required this.width, required this.name, required this.code, this.faint = false});
  @override
  Widget build(BuildContext context) {
    final h = width / 1.586;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    const cream = Color(0xFFF3E6C4);
    return SizedBox(
      width: width,
      height: h,
      child: CustomPaint(
        painter: _Kiswah(rtl),
        child: Padding(
          padding: EdgeInsets.fromLTRB(width * 0.065, h * 0.085, width * 0.065, h * 0.09),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('تبيان القرآن', style: TextStyle(fontSize: width * 0.040, fontWeight: FontWeight.w800, color: cream.withValues(alpha: 0.92), height: 1.2)),
              const Spacer(),
              Text(tr('مسابقة العمرة'), style: TextStyle(fontSize: width * 0.036, fontWeight: FontWeight.w700, color: cream.withValues(alpha: 0.66), height: 1.2)),
            ]),
            const Spacer(),
            SizedBox(
              width: width * 0.58,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(name, maxLines: 1, style: TextStyle(fontSize: width * 0.066, fontWeight: FontWeight.w800, color: cream.withValues(alpha: faint ? 0.45 : 1), height: 1.5)),
              ),
            ),
            if (code.isNotEmpty)
              Text(code, textDirection: TextDirection.ltr, style: TextStyle(fontSize: width * 0.036, fontWeight: FontWeight.w700, color: cream.withValues(alpha: 0.62), letterSpacing: width * 0.006, height: 1.4)),
          ]),
        ),
      ),
    );
  }
}

class _Kiswah extends CustomPainter {
  final bool rtl;
  _Kiswah(this.rtl);

  static const _g1 = Color(0xFFEFD68C), _g2 = Color(0xFFC29A3C), _g3 = Color(0xFF8F6C22);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final card = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.052));
    canvas.save();
    canvas.clipRRect(card);
    // the black silk
    canvas.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w, h), const [Color(0xFF2A261F), Color(0xFF14120E), Color(0xFF080706)], const [0, 0.5, 1]));
    // its weave: fine lines crossing, as the cloth shows its woven words when the light takes it
    final weave = Paint()
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.035);
    final step = w * 0.045;
    for (var x = -h; x < w + h; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + h, h), weave);
      canvas.drawLine(Offset(x + h, 0), Offset(x, h), weave);
    }
    // the belt
    final top = h * 0.275, bh = h * 0.17;
    final belt = Rect.fromLTWH(0, top, w, bh);
    Shader gold(Rect r) => ui.Gradient.linear(r.topLeft, r.bottomLeft, const [_g1, _g2, _g3], const [0, 0.55, 1]);
    canvas.drawRect(belt, Paint()..color = const Color(0xFF0E0C09));
    canvas.drawRect(Rect.fromLTWH(0, top, w, bh * 0.075), Paint()..shader = gold(belt));
    canvas.drawRect(Rect.fromLTWH(0, top + bh * 0.925, w, bh * 0.075), Paint()..shader = gold(belt));
    // its panels and the roundels between them
    final ph = bh * 0.56, pw = w * 0.20, gap = w * 0.085;
    final y = top + (bh - ph) / 2;
    var x = -pw * 0.42;
    while (x < w) {
      final r = Rect.fromLTWH(x, y, pw, ph);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(ph / 2)), Paint()..shader = gold(r));
      canvas.drawRRect(
          RRect.fromRectAndRadius(r.deflate(ph * 0.17), Radius.circular(ph / 2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ph * 0.055
            ..color = const Color(0xFF6E5216).withValues(alpha: 0.75));
      final c = Offset(x + pw + gap / 2, top + bh / 2);
      canvas.drawCircle(c, ph * 0.33, Paint()..shader = gold(Rect.fromCircle(center: c, radius: ph * 0.33)));
      canvas.drawCircle(c, ph * 0.15, Paint()..color = const Color(0xFF0E0C09));
      x += pw + gap;
    }
    // the door, at the side the page ends on
    final dw = w * 0.155, dh = h * 0.39;
    final dx = rtl ? w * 0.075 : w - w * 0.075 - dw;
    final door = Rect.fromLTWH(dx, h - dh - h * 0.0, dw, dh);
    canvas.drawRRect(RRect.fromRectAndCorners(door, topLeft: Radius.circular(w * 0.012), topRight: Radius.circular(w * 0.012)), Paint()..shader = gold(door));
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.004
      ..color = const Color(0xFF6E5216).withValues(alpha: 0.8);
    canvas.drawRect(door.deflate(dw * 0.11), inner);
    canvas.drawLine(Offset(door.center.dx, door.top + dw * 0.11), Offset(door.center.dx, door.bottom), inner);
    for (final sx in const [-1.0, 1.0]) {
      final leaf = Rect.fromCenter(center: Offset(door.center.dx + sx * dw * 0.20, door.top + dh * 0.36), width: dw * 0.22, height: dh * 0.36);
      canvas.drawRRect(RRect.fromRectAndRadius(leaf, Radius.circular(dw * 0.11)), inner);
      canvas.drawCircle(Offset(door.center.dx + sx * dw * 0.07, door.top + dh * 0.70), dw * 0.028, Paint()..color = const Color(0xFF6E5216));
    }
    // light across its upper part
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.5), Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h * 0.5), [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)]));
    canvas.restore();
    canvas.drawRRect(
        card.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.14));
  }

  @override
  bool shouldRepaint(_Kiswah o) => o.rtl != rtl;
}

/// The niche of stone the card stands in: a wall, an arch cut into it that deepens toward its top, and
/// a floor that takes the light.
class _Niche extends CustomPainter {
  final bool night;
  final double top;
  _Niche(this.night, this.top);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final wall = night ? const [Color(0xFF3A342C), Color(0xFF2B2620)] : const [Color(0xFFE9E1D4), Color(0xFFDCD1C0)];
    final deep = night ? const [Color(0xFF14110D), Color(0xFF2A251E), Color(0xFF3B352C)] : const [Color(0xFFA2937E), Color(0xFFCDBFAB), Color(0xFFE4DACA)];
    canvas.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), wall));
    // the arch: straight sides, then rising to a soft point
    final l = w * 0.085, r = w - w * 0.085, t = top + 14, spring = t + (r - l) * 0.56, foot = h;
    final arch = Path()
      ..moveTo(l, foot)
      ..lineTo(l, spring)
      ..cubicTo(l, spring - (r - l) * 0.40, w / 2 - (r - l) * 0.24, t + 4, w / 2, t)
      ..cubicTo(w / 2 + (r - l) * 0.24, t + 4, r, spring - (r - l) * 0.40, r, spring)
      ..lineTo(r, foot)
      ..close();
    canvas.save();
    canvas.clipPath(arch);
    canvas.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset(0, t), Offset(0, foot), deep, const [0, 0.55, 1]));
    // the shade its own edge throws inward, heavier at the side the light leaves
    canvas.drawPath(
        arch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.11
          ..color = Colors.black.withValues(alpha: night ? 0.42 : 0.20)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.06));
    canvas.drawPath(
        arch.shift(Offset(w * 0.03, w * 0.02)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.05
          ..color = Colors.black.withValues(alpha: night ? 0.30 : 0.13)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.035));
    // the floor of the niche
    final fy = foot - h * 0.20;
    final floor = Path()
      ..moveTo(l, foot)
      ..lineTo(l + (r - l) * 0.09, fy)
      ..lineTo(r - (r - l) * 0.09, fy)
      ..lineTo(r, foot)
      ..close();
    canvas.drawPath(floor, Paint()..shader = ui.Gradient.linear(Offset(0, fy), Offset(0, foot), night ? const [Color(0xFF39332A), Color(0xFF4A4338)] : const [Color(0xFFD9CEBC), Color(0xFFF0E8DA)]));
    canvas.drawLine(Offset(l + (r - l) * 0.09, fy), Offset(r - (r - l) * 0.09, fy), Paint()..strokeWidth = 1..color = Colors.black.withValues(alpha: night ? 0.35 : 0.10));
    canvas.restore();
    // the lip of the arch, where the wall turns in
    canvas.drawPath(
        arch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: night ? 0.10 : 0.65));
  }

  @override
  bool shouldRepaint(_Niche o) => o.night != night || o.top != top;
}

/// The Kaaba as the mark of the contest: its black cloth, the gold band round its upper part and its
/// door, on a pale disc rimmed in gold (or, on a dark card, on a disc of pale gold).
class KaabaMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const KaabaMark({super.key, this.size = 52, this.onDark = false});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _KaabaPaint(onDark, isDark(context))));
}

class _KaabaPaint extends CustomPainter {
  final bool onDark, night;
  _KaabaPaint(this.onDark, this.night);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, c = s.center(Offset.zero);
    const gold = Color(0xFFC9A24A), band = Color(0xFFD9B759);
    canvas.drawCircle(c, w / 2 - 1, Paint()..color = onDark ? const Color(0xFFF6EBD0) : (night ? const Color(0xFF2A251D) : const Color(0xFFFFFBF1)));
    canvas.drawCircle(c, w / 2 - 1, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.045..color = gold);
    final kb = Rect.fromCenter(center: c + Offset(0, w * 0.01), width: w * 0.47, height: w * 0.50);
    canvas.drawRRect(RRect.fromRectAndRadius(kb.shift(Offset(0, w * 0.02)), Radius.circular(w * 0.05)), Paint()..color = Colors.black.withValues(alpha: 0.22)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03));
    canvas.drawRRect(RRect.fromRectAndRadius(kb, Radius.circular(w * 0.05)), Paint()..shader = ui.Gradient.linear(kb.topLeft, kb.bottomRight, const [Color(0xFF2E2A22), Color(0xFF0D0B08)]));
    canvas.drawRect(Rect.fromLTWH(kb.left, kb.top + kb.height * 0.22, kb.width, kb.height * 0.15), Paint()..color = band);
    canvas.drawRect(Rect.fromLTWH(kb.left, kb.top + kb.height * 0.275, kb.width, kb.height * 0.04), Paint()..color = const Color(0xFF8A6A1E));
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(kb.left + kb.width * (0.11 + i * 0.212), kb.top + kb.height * 0.46, kb.width * 0.14, kb.height * 0.07), Radius.circular(w * 0.01)),
          Paint()..color = band.withValues(alpha: 0.85));
    }
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(kb.right - kb.width * 0.40, kb.bottom - kb.height * 0.40, kb.width * 0.22, kb.height * 0.34), topLeft: Radius.circular(w * 0.02), topRight: Radius.circular(w * 0.02)),
        Paint()..color = band);
    canvas.drawRect(Rect.fromLTWH(kb.left + 1, kb.bottom - kb.height * 0.07, kb.width - 2, kb.height * 0.04), Paint()..color = Colors.white.withValues(alpha: 0.2));
  }

  @override
  bool shouldRepaint(_KaabaPaint o) => o.onDark != onDark || o.night != night;
}

/// The ground of the participant's card: a warm dark pane with a fine lattice of eight-pointed forms in
/// faint gold, as the gates of the Two Mosques are worked.
class _Lattice extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topRight, r.bottomLeft, const [Color(0xFF4A3A22), Color(0xFF2A2116), Color(0xFF1C1610)], const [0, 0.6, 1]));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFFD9B759).withValues(alpha: 0.13);
    const u = 34.0;
    for (var y = -u; y < s.height + u; y += u) {
      for (var x = -u; x < s.width + u; x += u) {
        final c = Offset(x + u / 2, y + u / 2);
        // two squares, one turned an eighth of a turn: the eight-pointed form
        canvas.drawRect(Rect.fromCenter(center: c, width: u * 0.62, height: u * 0.62), line);
        final d = u * 0.62 / math.sqrt2;
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - d)
              ..lineTo(c.dx + d, c.dy)
              ..lineTo(c.dx, c.dy + d)
              ..lineTo(c.dx - d, c.dy)
              ..close(),
            line);
      }
    }
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(5), const Radius.circular(21)), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0xFFD9B759).withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(_Lattice o) => false;
}
