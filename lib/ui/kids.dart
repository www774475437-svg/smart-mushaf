import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../services/mic_once.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/quran.dart';
import '../services/cloud.dart';
import '../services/kids.dart';
import '../services/kids_voice.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'kids_banner.dart';
import 'kids_city.dart';
import 'page_route.dart';
import 'sf.dart';

/// «وضع الأطفال»: its door on «تصفح», the pages that explain it, the road of stages, the lessons, and
/// the parent's corner (what the child did, the code, the lock).

const Color _kGreen = Color(0xFF2E9E5B), _kRed = Color(0xFFC2453B);

Color _ink(BuildContext c) => Theme.of(c).colorScheme.onSurface;

/// The colours of the road. Every group of stages (seven letters, a surah) has its own colour, and its
/// lessons wear it, so the child sees that he has come into a new place.
const List<Color> _kTones = [
  Color(0xFF1F9E8F), // teal
  Color(0xFF3D7FD9), // blue
  Color(0xFF7B5FCF), // violet
  Color(0xFFDD5A6B), // rose
  Color(0xFFE98A2B), // orange
  Color(0xFF3FA364), // green
  Color(0xFFC9589F), // pink
];

List<int>? _toneAt;

/// The place of a stage's colour in [_kTones].
int kidToneIndex(int i) {
  final road = KidsStore.I.road;
  var t = _toneAt;
  if (t == null || t.length != road.length) {
    t = List<int>.filled(road.length, 0);
    var g = -1;
    for (var k = 0; k < road.length; k++) {
      if (road[k].group != null || g < 0) g++;
      t[k] = g % _kTones.length;
    }
    _toneAt = t;
  }
  return t[i.clamp(0, road.length - 1)];
}

Color kidTone(int i) => _kTones[kidToneIndex(i)];

/// A tone as ink on the page: a little deeper on white, a little lighter on black.
Color _toneInk(BuildContext c, Color tone) => isDark(c) ? Color.lerp(tone, Colors.white, 0.30)! : Color.lerp(tone, Colors.black, 0.14)!;

/// A tone as the face of a card: the page's own surface, washed with it.
Color _toneFace(BuildContext c, Color tone, [double much = 1]) =>
    Color.alphaBlend(tone.withValues(alpha: (isDark(c) ? 0.22 : 0.12) * much), Theme.of(c).colorScheme.surface);

/// The edge under a button that makes it stand up from the page.
Color _lip(Color tone) => Color.lerp(tone, Colors.black, 0.26)!;

/// The button of the children's pages: filled with the stage's colour, standing up from the page.
class _KidButton extends StatelessWidget {
  final String label;
  final Color tone;
  final VoidCallback? onTap;
  const _KidButton({required this.label, required this.tone, this.onTap});
  @override
  Widget build(BuildContext context) => Pulse(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 56,
            margin: const EdgeInsets.only(bottom: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.20)!, tone]),
              boxShadow: [BoxShadow(color: _lip(tone), offset: const Offset(0, 4))],
            ),
            child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white, height: 1.4)),
          ),
        ),
      );
}

/// The round button that listens (the microphone) or sounds.
class _KidRound extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final double size;
  final bool glow;
  const _KidRound(this.icon, this.tone, {this.size = 92, this.glow = false});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: size,
        height: size,
        margin: const EdgeInsets.only(bottom: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.22)!, tone]),
          border: Border.all(color: Colors.white.withValues(alpha: isDark(context) ? 0.40 : 0.92), width: 3),
          boxShadow: [
            if (glow) BoxShadow(color: tone.withValues(alpha: 0.24), spreadRadius: 10),
            BoxShadow(color: _lip(tone), offset: const Offset(0, 5)),
          ],
        ),
        child: Icon(icon, size: size * 0.44, color: Colors.white),
      );
}

TextStyle _quran(double size, {Color? color, double height = 1.6}) =>
    TextStyle(fontFamily: quranFont(), fontSize: size, color: color, height: height);

/// The door on «تصفح», under the tools and before «آية اليوم» (asked 2026-12-30). Nothing at all where the mode is not
/// offered.
class KidsDoor extends StatelessWidget {
  const KidsDoor({super.key});
  @override
  Widget build(BuildContext context) => kKidsOn ? const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 2), child: KidsBanner()) : const SizedBox.shrink();
}

Future<void> openKids(BuildContext context) async {
  await KidsStore.I.load();
  if (!context.mounted) return;
  final nav = Navigator.of(context, rootNavigator: true);
  if (!KidsStore.I.introSeen) {
    await nav.push(MaterialPageRoute(builder: (_) => const KidsIntro()));
    if (!KidsStore.I.introSeen) return;
  }
  await nav.push(MaterialPageRoute(builder: (_) => const KidsMap()));
}

/// When the parent left the app locked on the children's road, the app opens on it.
Future<void> openKidsIfLocked(BuildContext context) async {
  if (!kKidsOn) return;
  await KidsStore.I.load();
  if (!KidsStore.I.locked || !context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const KidsMap()));
}

// ───────────────────────────── the pages that explain it

class KidsIntro extends StatefulWidget {
  const KidsIntro({super.key});
  @override
  State<KidsIntro> createState() => _KidsIntroState();
}

class _KidsIntroState extends State<KidsIntro> {
  final _pc = PageController();
  int _i = 0;
  static const _pages = <(IconData, Color, String, String)>[
    (Sf.menu_book_rounded, Color(0xFF2F7D6B), 'طريق يتعلّم فيه طفلك القرآن', 'يبدأ بالأشكال والنقاط، ثم الحروف وأصواتها، ثم الكلمات والجمل، ويحفظ السور آية آية بصوت القارئ. وينفع الكبير الذي يريد أن يبدأ من الأول.'),
    (Sf.flag_rounded, Color(0xFF8A5E24), 'مرحلة تفتح التي بعدها', 'في كل مرحلة يسمع، ويرسم، ويختار، وينطق، ثم ينال نجومه. وما أخطأ فيه يعود إليه بعد أيام حتى يتقنه، وبعد كل مجموعة اختبار، ومع كل مرحلة يُبنى شيء في مدينته.'),
    (Sf.tune_rounded, Color(0xFF3D7FD9), 'اختر ما يناسب طفلك', ''),
    (Sf.lock_rounded, Color(0xFF6B4FA0), 'رمز لوليّ الأمر', 'من زر «وليّ الأمر» في أعلى الطريق تضع رمزًا من أربعة أرقام، وترى ما أنجزه طفلك كل يوم. وإذا قفلتَ الوضع لم يخرج الطفل منه إلى بقية التطبيق إلا برمزك.'),
    (Sf.person_rounded, Color(0xFFA8433A), 'إذا نسيت الرمز', 'سجّل دخولك بحسابك قبل وضع الرمز؛ فإذا نسيته أعدتَ ضبطه بالحساب نفسه. ولمنع الخروج من التطبيق كله استعمل «الوصول الموجَّه» من إعدادات الآيفون.'),
  ];

  void _next() {
    if (_i < _pages.length - 1) {
      _pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else {
      KidsStore.I.setIntroSeen();
      if (!KidsStore.I.levelSet) KidsStore.I.setLevel(KidsStore.I.level);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('وضع الأطفال'))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView.builder(
              controller: _pc,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (context, i) {
                final p = _pages[i];
                // on a small phone the words scroll; where there is room they stand in the middle
                return LayoutBuilder(builder: (context, box) {
                  final small = box.maxHeight < 470;
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: small ? 22 : 30, vertical: 10),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                              Container(
                                padding: EdgeInsets.all(small ? 12 : 20),
                                decoration: BoxDecoration(shape: BoxShape.circle, color: p.$2.withValues(alpha: isDark(context) ? 0.20 : 0.11)),
                                child: Orb(p.$1, p.$2, size: small || p.$4.isEmpty ? 64 : 104),
                              ),
                              SizedBox(height: small ? 14 : 26),
                              Text(tr(p.$3), textAlign: TextAlign.center, style: TextStyle(fontSize: small ? 20 : 24, fontWeight: FontWeight.w800, height: 1.5)),
                              const SizedBox(height: 12),
                              if (p.$4.isEmpty)
                                const _Levels()
                              else
                                Text(tr(p.$4), textAlign: TextAlign.center, style: TextStyle(fontSize: small ? 14.5 : 16, height: 1.9, color: softInk(context))),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  );
                });
              },
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < _pages.length; k++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: k == _i ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(color: k == _i ? _pages[_i].$2 : _pages[_i].$2.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(4)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: _KidButton(label: tr(_i < _pages.length - 1 ? 'التالي' : 'ابدأ'), tone: _pages[_i].$2, onTap: _next)),
          ),
        ]),
      ),
    );
  }
}

/// The three strengths of the road, one under another; the chosen one wears its colour.
class _Levels extends StatelessWidget {
  const _Levels();
  static const _tones = [Color(0xFF3FA364), Color(0xFF3D7FD9), Color(0xFFDD5A6B)];
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: KidsStore.I,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final (k, l) in kKidLevels.indexed)
            Pulse(
              low: 0.97,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  KidsStore.I.setLevel(k);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: EdgeInsets.only(top: k == 0 ? 0 : 10),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: _toneFace(context, _tones[k], KidsStore.I.level == k ? 1.4 : 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _tones[k].withValues(alpha: KidsStore.I.level == k ? 1 : 0.25), width: KidsStore.I.level == k ? 2.2 : 1.2),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // one step, two steps, three steps
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        for (var b = 0; b < 3; b++)
                          Container(
                            width: 6,
                            height: 8.0 + b * 5,
                            margin: const EdgeInsetsDirectional.only(end: 3),
                            decoration: BoxDecoration(color: b <= k ? _tones[k] : _tones[k].withValues(alpha: 0.22), borderRadius: BorderRadius.circular(3)),
                          ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(l.name), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5, color: _toneInk(context, _tones[k]))),
                        Text(tr(l.note), style: TextStyle(fontSize: 13, height: 1.7, color: softInk(context))),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

/// Bringing every voice at once, for the parent: what it weighs, and how far it has gone.
Future<void> showKidsDownload(BuildContext context) async {
  await KidsVoice.I.load();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => const _Download());
}

class _Download extends StatefulWidget {
  const _Download();
  @override
  State<_Download> createState() => _DownloadState();
}

class _DownloadState extends State<_Download> {
  bool _ayat = true;

  Future<void> _go() async {
    final ok = await KidsVoice.I.bringAll(ayat: _ayat);
    if (mounted) toast(context, tr(ok ? 'نزلت الأصوات كلها، وتعمل بلا إنترنت' : 'لم يكتمل التنزيل. ما نزل محفوظ، ويُكمَل من حيث وقف'));
  }

  static String _mb(double v) => v < 1 ? '1' : v.round().toString();

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListenableBuilder(
          listenable: KidsVoice.I,
          builder: (context, _) {
            final v = KidsVoice.I;
            final all = v.voiceMb + (_ayat ? v.ayatMb : 0);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('أصوات وضع الأطفال'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  tr('الأصوات تنزل وحدها كلما اقترب الطفل من المراحل التالية. والأفضل أن تحمّلها كلها مرة واحدة على الواي فاي، فلا تنقطع إذا انقطع الإنترنت.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.9, color: softInk(context)),
                ),
                const SizedBox(height: 14),
                SoftCard(
                  radius: 22,
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: Text(tr('صوت المعلّم في كل المراحل'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
                      Text(v.allVoice ? tr('محفوظ') : '${_mb(v.voiceMb)} ${tr('ميجا')}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: v.allVoice ? _kGreen : softInk(context))),
                      const SizedBox(width: 8),
                    ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      Expanded(child: Text('${tr('تلاوة جزأي عمّ وتبارك')} (${_mb(v.ayatMb)} ${tr('ميجا')})', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
                      Switch.adaptive(value: _ayat, activeTrackColor: _kGreen, onChanged: v.busyAll ? null : (x) => setState(() => _ayat = x)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 16),
                if (v.busyAll) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: v.wantAll == 0 ? null : v.doneAll / v.wantAll, minHeight: 10, backgroundColor: _kGreen.withValues(alpha: 0.16), valueColor: const AlwaysStoppedAnimation<Color>(_kGreen)),
                  ),
                  const SizedBox(height: 8),
                  Text('${v.wantAll == 0 ? 0 : (100 * v.doneAll / v.wantAll).floor()}%', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  SoftButton(label: tr('أوقف التنزيل'), soft: true, onTap: v.stopAll),
                ] else
                  _KidButton(label: '${tr('حمّل الآن')} • ${_mb(all)} ${tr('ميجا')}', tone: _kGreen, onTap: _go),
              ]),
            );
          },
        ),
      );
}

/// The word that asks for the internet: it shows while a voice that is needed has not come, and goes by itself.
class _NetNote extends StatelessWidget {
  const _NetNote();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: KidsVoice.I,
        builder: (context, _) => AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: !KidsVoice.I.needNet
              ? const SizedBox(width: double.infinity)
              : Container(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: _toneFace(context, _kTones[4]), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Icon(Sf.wifi_off_rounded, size: 17, color: _toneInk(context, _kTones[4])),
                    const SizedBox(width: 9),
                    Expanded(child: Text(tr('صِل الهاتف بالإنترنت لينزل صوت المعلّم. ينزل وحده.'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.5))),
                  ]),
                ),
        ),
      );
}

// ───────────────────────────── the road

class KidsMap extends StatefulWidget {
  const KidsMap({super.key});
  @override
  State<KidsMap> createState() => _KidsMapState();
}

class _KidsMapState extends State<KidsMap> {
  static const double _row = 104;
  late final ScrollController _sc;

  @override
  void initState() {
    super.initState();
    _sc = ScrollController(initialScrollOffset: math.max(0, KidsStore.I.current * _row - 230));
    if (!KidsStore.debugOn) KidsVoice.I.enter(KidsStore.I.current);
  }

  @override
  void dispose() {
    if (!KidsStore.debugOn) KidsVoice.I.leave();
    _sc.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    final st = KidsStore.I;
    if (st.locked) {
      final ok = await askKidsCode(context, tr('رمز وليّ الأمر للخروج'));
      if (!ok || !mounted) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _parent() async {
    final st = KidsStore.I;
    if (st.code.isNotEmpty) {
      final ok = await askKidsCode(context, tr('رمز وليّ الأمر'));
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    final was = st.level;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KidsParent()));
    // another strength is another road: the page goes to where the child stands on it
    if (mounted && was != st.level && _sc.hasClients) _sc.jumpTo((st.current * _row - 230).clamp(0, _sc.position.maxScrollExtent).toDouble());
  }

  Future<void> _open(int i) async {
    final st = KidsStore.I;
    if (!st.open(i)) {
      // the test of the group he stands in may be tried early, by one who knows it already
      final s = st.road[i];
      final next = st.road.indexWhere((x) => x.kind == KidKind.test, st.current);
      if (s.kind == KidKind.test && i == next) return _early(i);
      toast(context, tr('أكمل المرحلة التي قبلها لتفتح هذه'));
      return;
    }
    // at the strong level nothing new opens before what was missed is gone over
    if (st.lv.gate && i == st.current && !st.did(i) && st.due.isNotEmpty) {
      toast(context, tr('نراجع أولًا ما أخطأنا فيه'));
      await _daily();
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => KidsLesson(index: i)));
    if (mounted && !KidsStore.debugOn) KidsVoice.I.near(st.current);
  }

  Future<void> _daily() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KidsLesson(index: -1)));

  Future<void> _early(int i) async {
    final yes = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('هل يعرف هذا من قبل؟'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(tr('يدخل الاختبار الآن. فإن نجح تجاوز مراحل هذه المجموعة وانتقل إلى ما بعدها، وتبقى مفتوحة له متى أراد.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.9, color: softInk(c))),
            const SizedBox(height: 16),
            _KidButton(label: tr('ابدأ الاختبار'), tone: kidTone(i), onTap: () => Navigator.pop(c, true)),
            const SizedBox(height: 10),
            SoftButton(label: tr('لا، يكمل من مكانه'), soft: true, onTap: () => Navigator.pop(c, false)),
          ]),
        ),
      ),
    );
    if (yes == true && mounted) await Navigator.of(context).push(MaterialPageRoute(builder: (_) => KidsLesson(index: i)));
  }

  double _x(int i, double w) => w / 2 + math.sin(i * 0.82) * math.min(w * 0.27, 120);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: KidsStore.I,
      builder: (context, _) {
        final st = KidsStore.I;
        final road = st.road;
        final cur = st.current;
        final here = kidTone(cur);
        final page = Theme.of(context).scaffoldBackgroundColor;
        final due = st.due.length;
        // locked on the children's road: the bar of the app is not there to leave by
        barAwayWhen(this.context, st.locked);
        final low = MediaQuery.of(context).size.height < 640;
        return PopScope(
          canPop: !st.locked,
          onPopInvokedWithResult: (did, _) {
            if (!did) _leave();
          },
          child: Scaffold(
            appBar: GlassAppBar(
              automaticallyImplyLeading: !st.locked,
              title: Text(tr('وضع الأطفال')),
              actions: [
                ListenableBuilder(
                  listenable: KidsVoice.I,
                  builder: (context, _) => IconButton(
                    tooltip: tr('حمّل الأصوات كلها'),
                    icon: Icon(KidsVoice.I.allVoice ? Sf.download_for_offline_rounded : Sf.download_for_offline_outlined, size: 23, color: KidsVoice.I.allVoice ? _kGreen : brownOf(context)),
                    onPressed: () => showKidsDownload(context),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: _Chip(icon: st.locked ? Sf.lock_rounded : Sf.person_rounded, label: tr('وليّ الأمر'), onTap: _parent),
                ),
              ],
            ),
            // the page takes a breath of the colour of the place the child stands in
            body: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.55],
                  colors: [Color.alphaBlend(here.withValues(alpha: isDark(context) ? 0.16 : 0.10), page), page],
                ),
              ),
              child: Column(children: [
                const _NetNote(),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      child: _CityCard(tone: here, low: low),
                    ),
                  ),
                ),
                // what was missed and is due today: one lesson that gathers it
                if (due > 0)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                        child: Pulse(
                          low: 0.97,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _daily,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
                              decoration: BoxDecoration(color: _toneFace(context, _kTones[3]), borderRadius: BorderRadius.circular(18), border: Border.all(color: _kTones[3].withValues(alpha: 0.35))),
                              child: Row(children: [
                                Icon(Sf.repeat_rounded, size: 18, color: _toneInk(context, _kTones[3])),
                                const SizedBox(width: 9),
                                Expanded(child: Text('${tr('مراجعة اليوم')} • ${ar(due)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _toneInk(context, _kTones[3])))),
                                FwdIcon(size: 15, color: _toneInk(context, _kTones[3])),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final w = box.maxWidth;
                    final piece = w < 350 ? 74.0 : 88.0;
                    return ListView.builder(
                      controller: _sc,
                      padding: EdgeInsets.only(top: 14, bottom: barRoom(context) + 40),
                      itemExtent: _row,
                      itemCount: road.length,
                      itemBuilder: (context, i) {
                        final s = road[i];
                        final x = _x(i, w);
                        final did = st.did(i);
                        final state = did ? 2 : (i == cur ? 1 : (i < cur ? 3 : 0));
                        final tone = kidTone(i);
                        final node = _Node(stage: s, state: state, stars: st.stars[s.id] ?? 0, tone: tone, onTap: () => _open(i));
                        final left = x < w / 2;
                        // the city stands across from the stage; where a group's name is, it leaves it the place
                        final side = left ? math.min(w - piece - 6, x + 62) : math.max(6.0, x - 62 - piece);
                        return Stack(clipBehavior: Clip.none, children: [
                          if (s.group == null)
                            Positioned(
                              left: side,
                              top: _row - piece - 6,
                              child: IgnorePointer(child: RepaintBoundary(child: CityPiece(kind: cityKind(i, s.gift), built: did, tone: tone, size: piece))),
                            ),
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _Path(
                                from: Offset(x, _row / 2),
                                to: i + 1 < road.length ? Offset(_x(i + 1, w), _row * 1.5) : null,
                                color: i < cur ? tone : tone.withValues(alpha: isDark(context) ? 0.30 : 0.22),
                                walked: i < cur,
                              ),
                            ),
                          ),
                          if (s.group != null)
                            Positioned(
                              top: _row / 2 - 17,
                              left: left ? x + 58 : null,
                              right: left ? null : w - x + 58,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: (left ? w - x : x) - 64),
                                child: FittedBox(fit: BoxFit.scaleDown, child: _GroupTag(s.group!, dim: i > cur, tone: tone)),
                              ),
                            ),
                          Positioned(
                            left: x - 50,
                            top: 0,
                            width: 100,
                            height: _row,
                            // what is not reached yet is all there to be seen, behind a thin veil of glass
                            child: state == 0
                                ? Opacity(opacity: 0.78, child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 1.1, sigmaY: 1.1), child: node))
                                : node,
                          ),
                        ]);
                      },
                    );
                  }),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// The card over the road: the city as it stands now, the day's goal, and the days in a row.
class _CityCard extends StatelessWidget {
  final Color tone;
  final bool low;
  const _CityCard({required this.tone, required this.low});

  static const List<(int, String)> _ages = [(0, 'أرض تنتظر البناء'), (1, 'أول بيت'), (8, 'حارة صغيرة'), (30, 'قرية'), (90, 'بلدة'), (220, 'مدينة'), (600, 'مدينة كبيرة')];

  @override
  Widget build(BuildContext context) {
    final st = KidsStore.I;
    final road = st.road;
    final cur = st.current;
    // the last things built, for the view: no more than it can show
    final built = <(int, Color)>[];
    for (var i = math.min(cur, road.length - 1); i >= 0 && built.length < 24; i--) {
      if (st.did(i)) built.insert(0, (cityKind(i, road[i].gift), kidTone(i)));
    }
    var age = 0;
    for (var k = 0; k < _ages.length; k++) {
      if (st.done >= _ages[k].$1) age = k;
    }
    final goal = st.lv.goal, now = math.min(st.today, goal);
    final ink = _toneInk(context, tone);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _toneFace(context, tone, 0.55),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: tone.withValues(alpha: 0.22)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: low ? 64 : 96, child: RepaintBoundary(child: CityView(built: built, done: st.done, gifts: st.gifts))),
        Padding(
          padding: EdgeInsets.fromLTRB(8, low ? 5 : 8, 8, 2),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('مدينتك')}: ${tr(_ages[age].$2)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.4, color: ink)),
                Text('${ar(st.done)} ${tr('مرحلة')} • ${ar(st.starsAll)} ${tr('نجمة')} • ${ar(st.gifts)} ${tr('هدية')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.5, color: softInk(context))),
              ]),
            ),
            const SizedBox(width: 10),
            // the goal of the day: a mark for each stage it asks for
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (var k = 0; k < goal; k++)
                  Container(
                    width: 11,
                    height: 11,
                    margin: const EdgeInsetsDirectional.only(start: 4),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: k < now ? _kGreen : tone.withValues(alpha: 0.20)),
                  ),
              ]),
              const SizedBox(height: 4),
              Text(now >= goal ? tr('تمّ هدف اليوم') : (st.streak > 1 ? '${tr('هدف اليوم')} • ${ar(st.streak)} ${tr('يوم متتالٍ')}' : tr('هدف اليوم')),
                  style: TextStyle(fontSize: 11.5, height: 1.4, fontWeight: FontWeight.w700, color: now >= goal ? _kGreen : softInk(context))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Chip({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final b = brownOf(context);
    return Pulse(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: b.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: b),
            // on the narrowest phones the mark alone, so the page's name is read whole
            if (MediaQuery.of(context).size.width >= 350) const SizedBox(width: 6),
            if (MediaQuery.of(context).size.width >= 350) Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: b)),
          ]),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String value, label;
  const _Count(this.icon, this.tone, this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: SoftCard(
          radius: 20,
          tint: tone,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(children: [
            Icon(icon, size: 20, color: _toneInk(context, tone)),
            const SizedBox(width: 7),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.3))),
                Text(label, style: TextStyle(fontSize: 11.5, color: softInk(context), height: 1.3)),
              ]),
            ),
          ]),
        ),
      );
}

class _GroupTag extends StatelessWidget {
  final String text;
  final bool dim;
  final Color tone;
  const _GroupTag(this.text, {required this.dim, required this.tone});
  @override
  Widget build(BuildContext context) {
    // a place the child has reached carries its name on its own colour; one ahead only hints at it
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(
        color: dim ? _toneFace(context, tone) : tone,
        borderRadius: BorderRadius.circular(16),
        border: dim ? Border.all(color: tone.withValues(alpha: 0.30)) : null,
        boxShadow: dim ? null : [BoxShadow(color: _lip(tone), offset: const Offset(0, 3))],
      ),
      child: Text(tr(text), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: dim ? _toneInk(context, tone) : Colors.white)),
    );
  }
}

class _Path extends CustomPainter {
  final Offset from;
  final Offset? to;
  final Color color;

  /// The part of the road already walked: full colour, with a light line down its middle.
  final bool walked;
  _Path({required this.from, required this.to, required this.color, this.walked = false});
  @override
  void paint(Canvas canvas, Size size) {
    if (to == null) return;
    final p = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(from.dx, from.dy + 44, to!.dx, to!.dy - 44, to!.dx, to!.dy);
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round
          ..color = color);
    if (walked) {
      canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.45));
    }
  }

  @override
  bool shouldRepaint(_Path o) => o.from != from || o.to != to || o.color != color || o.walked != walked;
}

/// A stage on the road: 0 not reached, 1 the one to do now, 2 done, 3 open behind him and not done.
class _Node extends StatelessWidget {
  final KidStage stage;
  final int state, stars;
  final VoidCallback onTap;
  final Color tone;
  const _Node({required this.stage, required this.state, required this.stars, required this.tone, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final size = state == 1 ? 76.0 : 64.0;
    // done and the one in hand are filled with the colour of their place; what is ahead is only washed with it
    final face = switch (state) {
      0 || 3 => [_toneFace(context, tone), _toneFace(context, tone, 1.6)],
      _ => [Color.lerp(tone, Colors.white, state == 1 ? 0.26 : 0.16)!, tone],
    };
    final ink = state == 0 || state == 3 ? _toneInk(context, tone).withValues(alpha: 0.85) : Colors.white;
    final ayah = stage.kind == KidKind.ayah;
    // the stages that teach nothing new are known by what they are: a review, a test, a habit, ayat joined
    final icon = switch (stage.kind) {
      KidKind.review => Sf.repeat_rounded,
      KidKind.test => Sf.military_tech_rounded,
      KidKind.habit => Sf.volunteer_activism_rounded,
      KidKind.link => Sf.link_rounded,
      _ => null,
    };
    return Pulse(
      low: 0.93,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: face),
                border: Border.all(color: state == 0 || state == 3 ? tone.withValues(alpha: state == 3 ? 0.60 : 0.30) : Colors.white.withValues(alpha: isDark(context) ? 0.55 : 0.95), width: state == 1 ? 3.5 : 2.5),
                boxShadow: [
                  if (state == 1) BoxShadow(color: tone.withValues(alpha: 0.24), spreadRadius: 7),
                  if (state != 0 && state != 3) BoxShadow(color: _lip(tone), offset: const Offset(0, 4)),
                ],
              ),
              child: icon != null
                  ? Icon(icon, size: size * 0.40, color: ink)
                  : ayah
                      ? Text(stage.mark, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink))
                      : stage.mark.startsWith('#')
                          ? SizedBox(width: size * 0.44, height: size * 0.44, child: CustomPaint(painter: _ShapePaint(stage.mark, ink)))
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(7, 0, 7, 6),
                              child: FittedBox(fit: BoxFit.scaleDown, child: Text(stage.mark, style: _quran(34, color: ink, height: 1.25))),
                            ),
            ),
            if (state == 0)
              PositionedDirectional(
                bottom: -2,
                end: -2,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle, border: Border.all(color: tone.withValues(alpha: 0.35))),
                  child: Icon(Sf.lock_rounded, size: 12, color: _toneInk(context, tone)),
                ),
              ),
            if (stage.gift)
              PositionedDirectional(
                top: -4,
                start: -4,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: state == 2 ? _kGreen : const Color(0xFFE0A21F), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: Icon(state == 2 ? Sf.check_rounded : Sf.celebration_rounded, size: 13, color: Colors.white),
                ),
              ),
          ]),
          SizedBox(height: state == 1 ? 9 : 7),
          SizedBox(
            height: 14,
            child: state == 2
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var k = 0; k < 3; k++) Icon(k < stars ? Sf.star_rounded : Sf.star_border_rounded, size: 13, color: const Color(0xFFE0A21F)),
                  ])
                : (state == 1 ? Text(tr('ابدأ'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _toneInk(context, tone), height: 1.1)) : null),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────────── what a lesson shows

/// Something shown large or on a choice: letters and words in the mushaf's own hand, or a shape ('#circle').
class _Glyph extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final double height;
  const _Glyph(this.text, {required this.size, required this.color, this.height = 1.5});
  @override
  Widget build(BuildContext context) => text.startsWith('#')
      ? Padding(padding: EdgeInsets.only(top: size * 0.18, bottom: size * 0.10), child: SizedBox(width: size, height: size, child: CustomPaint(painter: _ShapePaint(text, color))))
      : Text(text, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: _quran(size, color: color, height: height));
}

/// The line of a shape inside a square of side one.
Path _shapePath(String token) {
  final p = Path();
  switch (token) {
    case '#circle':
      p.addOval(const Rect.fromLTWH(0.12, 0.12, 0.76, 0.76));
    case '#square':
      p.addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0.15, 0.15, 0.70, 0.70), const Radius.circular(0.04)));
    case '#triangle':
      p
        ..moveTo(0.50, 0.12)
        ..lineTo(0.90, 0.84)
        ..lineTo(0.10, 0.84)
        ..close();
    default:
      p
        ..moveTo(0.92, 0.50)
        ..lineTo(0.08, 0.50);
  }
  return p;
}

class _ShapePaint extends CustomPainter {
  final String token;
  final Color color;
  const _ShapePaint(this.token, this.color);

  static void draw(Canvas c, Size s, String token, Color color) {
    final u = s.shortestSide;
    c.save();
    c.translate((s.width - u) / 2, (s.height - u) / 2);
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void dot(double x, double y, [double r = 0.11]) => c.drawCircle(Offset(x * u, y * u), r * u, fill);
    switch (token) {
      case '#dot1':
        dot(0.50, 0.50);
      case '#dot2':
        dot(0.30, 0.50);
        dot(0.70, 0.50);
      case '#dot3':
        dot(0.50, 0.30);
        dot(0.28, 0.66);
        dot(0.72, 0.66);
      case '#above' || '#below':
        final up = token == '#above';
        c.drawLine(Offset(0.10 * u, (up ? 0.72 : 0.28) * u), Offset(0.90 * u, (up ? 0.72 : 0.28) * u), line);
        dot(0.50, up ? 0.34 : 0.66);
      default:
        c.drawPath(_shapePath(token).transform((Matrix4.identity()..scaleByDouble(u, u, u, 1)).storage), line);
    }
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, token, color);
  @override
  bool shouldRepaint(_ShapePaint o) => o.token != token || o.color != color;
}

/// A letter or a shape the child goes over with his finger: it is there faintly, and takes its colour where the
/// finger has passed. When enough of it is gone over it is done.
class _Trace extends StatefulWidget {
  final String text;
  final Color tone;

  /// Out of a hundred: how much of it must be gone over.
  final int need;
  final VoidCallback onDone;
  const _Trace({super.key, required this.text, required this.tone, required this.need, required this.onDone});
  @override
  State<_Trace> createState() => _TraceState();
}

class _TraceState extends State<_Trace> {
  final List<List<Offset>> _lines = [];
  final ValueNotifier<int> _beat = ValueNotifier(0);
  List<Offset>? _spots;
  List<int> _piece = const [];
  Set<int> _hit = {};
  double _side = 0;
  bool _done = false, _reading = false;

  /// How the letter is brought inside its frame: its size as a share of what it would be, and where it moves to
  /// (in shares of the frame's side). Some letters hang far under their line (ح، ع، ج) and came out of the frame
  /// (he showed it on 2026-12-31): the letter's own ink is measured once, and it is made to stand whole inside.
  double _fs = 1, _fx = 0, _fy = 0;
  bool _fit = false;

  void _draw(Canvas c, double side, Color color) {
    if (widget.text.startsWith('#')) {
      _ShapePaint.draw(c, Size.square(side), widget.text, color);
      return;
    }
    // not drawn until its place inside the frame is known (a few thousandths of a second)
    if (!_fit) return;
    c.save();
    c.translate(_fx * side, _fy * side);
    c.scale(_fs);
    _letter(c, side, color);
    c.restore();
  }

  /// The ink of the letter as it would stand untouched, measured on a ground twice the frame's side, so that what
  /// hangs out of the frame is seen too. Then: its size and place so that all of it is inside, in the middle.
  Future<void> _measure() async {
    const m = 120;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.scale(m / (2 * _side));
    c.translate(_side * 0.5, _side * 0.5);
    _letter(c, _side, const Color(0xFF000000));
    final im = await rec.endRecording().toImage(m, m);
    final d = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
    im.dispose();
    if (d == null) return;
    var l = m, t = m, r = -1, b = -1;
    for (var y = 0; y < m; y++) {
      for (var x = 0; x < m; x++) {
        if (d.getUint8((y * m + x) * 4 + 3) > 60) {
          if (x < l) l = x;
          if (x > r) r = x;
          if (y < t) t = y;
          if (y > b) b = y;
        }
      }
    }
    if (r < 0) return;
    // in shares of the frame's side: 0 is its edge on one side and 1 its edge on the other
    double at(int v) => v * 2 / m - 0.5;
    final x0 = at(l), x1 = at(r + 1), y0 = at(t), y1 = at(b + 1);
    const room = 0.80;
    final s = math.min(1.0, math.min(room / (x1 - x0), room / (y1 - y0)));
    _fs = s;
    _fx = 0.5 - (x0 + x1) / 2 * s;
    _fy = 0.5 - (y0 + y1) / 2 * s;
  }

  void _letter(Canvas c, double side, Color color) {
    // the letter as large as the place allows, in its middle
    var f = side * 0.86;
    TextPainter make() => TextPainter(text: TextSpan(text: widget.text, style: _quran(f, color: color, height: 1.35)), textDirection: TextDirection.rtl)..layout();
    var tp = make();
    if (tp.width > side * 0.92) {
      f *= side * 0.92 / tp.width;
      tp = make();
    }
    tp.paint(c, Offset((side - tp.width) / 2, (side - tp.height) / 2 - side * 0.03));
  }

  /// The places of the letter that the finger must pass: read once from its own picture.
  Future<void> _read() async {
    if (_reading) return;
    _reading = true;
    if (!_fit && !widget.text.startsWith('#')) {
      try {
        await _measure();
      } catch (_) {}
      _fit = true;
      if (!mounted) return;
      _beat.value++;
    }
    const n = 72;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.scale(n / _side);
    _draw(c, _side, const Color(0xFF000000));
    try {
      final im = await rec.endRecording().toImage(n, n);
      final d = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
      im.dispose();
      if (d == null || !mounted) return;
      final on = <(int, int)>[
        for (var y = 0; y < n; y += 2)
          for (var x = 0; x < n; x += 2)
            if (d.getUint8((y * n + x) * 4 + 3) > 110) (x, y),
      ];
      // the letter's separate pieces, its body and each of its dots: none may be left out
      final piece = List<int>.filled(on.length, -1), where = {for (final (k, o) in on.indexed) o: k};
      var c0 = 0;
      for (var k = 0; k < on.length; k++) {
        if (piece[k] >= 0) continue;
        final way = [k];
        piece[k] = c0;
        while (way.isNotEmpty) {
          final (x, y) = on[way.removeLast()];
          for (final dx in const [-2, 0, 2]) {
            for (final dy in const [-2, 0, 2]) {
              final j = where[(x + dx, y + dy)];
              if (j != null && piece[j] < 0) {
                piece[j] = c0;
                way.add(j);
              }
            }
          }
        }
        c0++;
      }
      _piece = piece;
      _spots = [for (final (x, y) in on) Offset(x / n, y / n)];
    } catch (_) {}
  }

  /// Whether the finger passed over every piece of it: a letter without its dot is another letter.
  bool _pieces() {
    final all = <int, int>{}, got = <int, int>{};
    for (var k = 0; k < _piece.length; k++) {
      all[_piece[k]] = (all[_piece[k]] ?? 0) + 1;
      if (_hit.contains(k)) got[_piece[k]] = (got[_piece[k]] ?? 0) + 1;
    }
    return all.entries.every((e) => (got[e.key] ?? 0) * 2 >= e.value);
  }

  void _at(Offset o, {bool start = false}) {
    if (_done) return;
    if (start || _lines.isEmpty) _lines.add([]);
    final l = _lines.last, from = l.isEmpty ? o : l.last;
    l.add(o);
    final spots = _spots;
    if (spots != null && spots.isNotEmpty) {
      final r = _side * 0.085;
      for (var k = 0; k < spots.length; k++) {
        if (_hit.contains(k)) continue;
        final s = spots[k] * _side;
        // how near the finger's way came to this place
        final v = o - from;
        final len = v.distanceSquared;
        final t = len == 0 ? 0.0 : (((s - from).dx * v.dx + (s - from).dy * v.dy) / len).clamp(0.0, 1.0);
        if ((from + v * t - s).distance <= r) _hit.add(k);
      }
      if (_hit.length * 100 >= spots.length * widget.need && _pieces()) {
        _done = true;
        HapticFeedback.lightImpact();
        widget.onDone();
      }
    }
    _beat.value++;
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _side = math.min(box.maxWidth, box.maxHeight);
        if (_spots == null) _read();
        return Center(
          child: Stack(alignment: Alignment.bottomRight, children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanDown: (d) => _at(d.localPosition, start: true),
              onPanUpdate: (d) => _at(d.localPosition),
              child: Container(
                width: _side,
                height: _side,
                decoration: BoxDecoration(
                  color: _toneFace(context, widget.tone, 0.8),
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(color: widget.tone.withValues(alpha: 0.35), width: 2),
                ),
                child: RepaintBoundary(child: CustomPaint(painter: _TracePaint(this, widget.tone, isDark(context), _beat))),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton(
                tooltip: tr('ابدأ من جديد'),
                icon: Icon(Sf.refresh_rounded, size: 22, color: _toneInk(context, widget.tone)),
                onPressed: () {
                  if (_done) return;
                  _lines.clear();
                  _hit = {};
                  _beat.value++;
                },
              ),
            ),
          ]),
        );
      });
}

class _TracePaint extends CustomPainter {
  final _TraceState s;
  final Color tone;
  final bool dark;
  _TracePaint(this.s, this.tone, this.dark, Listenable beat) : super(repaint: beat);
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    s._draw(canvas, side, tone.withValues(alpha: dark ? 0.30 : 0.22));
    if (s._lines.isEmpty) return;
    // where the finger passed, the letter itself comes out in full colour
    canvas.saveLayer(Offset.zero & size, Paint());
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = side * 0.17
      ..color = const Color(0xFF000000);
    for (final l in s._lines) {
      if (l.length == 1) {
        canvas.drawCircle(l.first, side * 0.085, Paint()..color = const Color(0xFF000000));
      } else {
        canvas.drawPath(Path()..addPolygon(l, false), p);
      }
    }
    canvas.saveLayer(Offset.zero & size, Paint()..blendMode = BlendMode.srcIn);
    s._draw(canvas, side, dark ? Color.lerp(tone, Colors.white, 0.22)! : tone);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TracePaint o) => o.tone != tone || o.dark != dark;
}

// ───────────────────────────── the lesson

/// One step of a lesson.
class _Step {
  /// learn | trace | pick | order | say | rule | listen | next | recite
  final String kind;
  final String prompt;

  /// What is shown large; the recordings said when the step opens, and those the speaker says again.
  final List<String> show;
  final List<String> talk, hear;

  /// The right answer among [choices], and the recording of each choice (what is touched is said).
  final String answer;
  final List<String> choices;
  final Map<String, String> clips;

  /// What the step asks about (a key of [KidItem]): a mistake in it is kept under this name.
  final String item;

  /// The words shown large, or the choices, are plain words of the app (a rule's name), not letters to read.
  final bool plainShow, plainChoices;

  /// A rule's own words, under its name; where a habit comes from.
  final String note;

  /// The ayah heard in the step.
  final int g;

  /// The question came back after it was missed.
  final bool again;
  const _Step(this.kind, this.prompt,
      {this.show = const [], this.talk = const [], this.hear = const [], this.answer = '', this.choices = const [], this.clips = const {}, this.item = '', this.plainShow = false, this.plainChoices = false, this.note = '', this.g = -1, this.again = false});

  _Step once() => _Step(kind, prompt, show: show, talk: talk, hear: hear, answer: answer, choices: [...choices]..shuffle(), clips: clips, item: item, plainShow: plainShow, plainChoices: plainChoices, note: note, g: g, again: true);
}

final RegExp _tashkeel = RegExp('[\u064B-\u0652\u0670\u0640\u06D6-\u06ED\u08F0-\u08F2]');
/// The small round over a letter that is written and not read: it needs the words around it to be drawn well.
const String _silent = '\u06DF';
String _bare(String s) => s.replaceAll(_tashkeel, '').replaceAll(RegExp('[أإآٱ]'), 'ا');

class KidsLesson extends StatefulWidget {
  /// The stage's place on the road; -1 for the day's review of what was missed.
  final int index;

  /// For the picture tests: the lesson opens at this step.
  final int debugStep;
  const KidsLesson({super.key, required this.index, this.debugStep = 0});
  @override
  State<KidsLesson> createState() => _KidsLessonState();
}

class _KidsLessonState extends State<KidsLesson> {
  bool get _daily => widget.index < 0;
  late final KidStage stage = _daily ? KidStage(-1, KidKind.review, id: 'daily', pool: KidsStore.I.due.take(KidsStore.I.lv.review + 4).toList(), name: 'مراجعة اليوم') : KidsStore.I.road[widget.index];
  late final Color tone = _daily ? _kTones[3] : kidTone(widget.index);
  final KidLevel lv = KidsStore.I.lv;
  bool get _exam => stage.kind == KidKind.test;

  /// The colour of the k-th choice: four choices, four colours, the stage's own first.
  Color _hue(int k) => _kTones[((_daily ? 3 : kidToneIndex(widget.index)) + k * 2) % _kTones.length];
  late final math.Random _rnd = KidsStore.debugOn ? math.Random(widget.index * 7919 + 13) : math.Random();
  late final List<_Step> steps = _build();
  int _i = 0, _mistakes = 0, _asked = 0, _rightOnes = 0;
  bool _finished = false, _goal = false, _failed = false;
  final _watch = Stopwatch()..start();

  // the step in hand
  String? _picked;
  bool _right = false;
  int _heard = 0;
  bool _noSound = false, _traced = false;
  final List<int> _placed = [];
  List<int> _order = [];
  final SpeechToText _stt = SpeechToText();
  bool _sttReady = false, _listening = false;
  String _said = '';
  int _tries = 0;

  @override
  void initState() {
    super.initState();
    _i = widget.debugStep.clamp(0, steps.length - 1);
    // for the picture tests: a step below zero opens the page of the finished stage
    _finished = widget.debugStep < 0;
    if (!KidsStore.debugOn) KidsVoice.I.enter(_daily ? KidsStore.I.current : widget.index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    barAwayWhen(context, KidsStore.I.locked);
  }

  @override
  void dispose() {
    KidsStore.I.spent(_watch.elapsed.inSeconds);
    if (!KidsStore.debugOn) {
      KidsVoice.I.leave();
      KidsVoice.I.hush();
    }
    if (_listening) _stt.stop();
    super.dispose();
  }

  // ── what is asked

  /// A question about one thing: its name or its sound is said, and it is found among others.
  _Step _ask(String key, {bool near = true, int? of}) {
    final it = KidItem(key);
    var n = (of ?? lv.choices) - 1;
    if (it.kind == 'l' || (it.kind == 'h' && n > 2)) n = math.min(n, 2);
    final h = it.kind == 'h' ? kKidHabits[it.at[0]] : null;
    final far = h != null && h.wrong.isNotEmpty ? const <String>[] : it.others(n, _rnd, near: near);
    final clips = {it.show: it.clip, for (final o in far) KidItem(o).show: KidItem(o).clip};
    final all = <String>{it.show, if (h != null) ...h.wrong.take(n), for (final o in far) KidItem(o).show}.toList()..shuffle(_rnd);
    return _Step(
      'pick',
      switch (it.kind) {
        'n' => 'أين حرف ${kKidLetters[it.at[0]].name}؟',
        'x' => 'أين ${kKidShapes[it.at[0]].$3.replaceAll(_tashkeel, '')}؟',
        'h' => h!.ask,
        _ => 'اسمع ثم اختر ما سمعت',
      },
      talk: [if (it.askClip != null) it.askClip! else it.clip],
      hear: [if (it.askClip != null) it.askClip! else it.clip],
      answer: it.show,
      choices: all,
      clips: clips,
      item: key,
    );
  }

  /// How many dots the letter has.
  _Step? _dots(int l) {
    final n = kKidDots[l];
    if (n == null) return null;
    return _Step('pick', 'كم نقطة لهذا الحرف؟',
        show: [kKidLetters[l].ch], talk: const ['c_dots'], hear: const ['c_dots'], answer: '#dot$n', choices: const ['#dot1', '#dot2', '#dot3'], clips: const {'#dot1': 'x4', '#dot2': 'x5', '#dot3': 'x6'}, item: 'n:$l');
  }

  /// Questions drawn from a pool: none twice while there are others, and what was missed before comes first.
  List<_Step> _from(List<String> pool, int n, {bool near = true}) {
    final old = [for (final k in pool) if (KidsStore.I.miss.containsKey(k)) k]..shuffle(_rnd);
    final rest = [for (final k in pool) if (!old.contains(k)) k]..shuffle(_rnd);
    return [for (final k in [...old.take(n ~/ 2 + 1), ...rest, ...old.skip(n ~/ 2 + 1)].take(n)) _ask(k, near: near)];
  }

  List<_Step> _build() {
    final out = <_Step>[];
    final deep = lv.asks;
    final k = stage;
    switch (k.kind) {
      case KidKind.review || KidKind.test:
        out.addAll(_from(k.pool, _daily ? k.pool.length : (_exam ? lv.test : lv.review), near: deep > 1));
        if (out.isEmpty) out.add(_ask('n:0'));
        return out;
      case KidKind.shape:
        final ids = kKidShapeStages[k.n].$2;
        for (final x in ids) {
          out.add(_Step('learn', kKidShapes[x].$3.replaceAll(_tashkeel, ''), show: [kKidShapes[x].$1], talk: ['x$x'], hear: ['x$x']));
        }
        if (k.n < 4) out.add(_Step('trace', 'ارسم بإصبعك فوق الخط', show: [kKidShapes[ids.first].$1], talk: const ['c_trace'], hear: ['x${ids.first}']));
        for (var a = 0; a < math.max(deep, ids.length); a++) {
          out.add(_ask('x:${ids[a % ids.length]}', of: ids.length == 1 ? lv.choices : ids.length));
        }
        return out;
      case KidKind.letter:
        final l = kKidLetters[k.letter], id = 'n:${k.letter}';
        final nn = k.letter.toString().padLeft(2, '0');
        out.add(_Step('learn', 'هذا حرف ${l.name}', show: [l.ch], talk: ['tn$nn'], hear: ['n$nn']));
        out.add(_Step('trace', 'ارسم بإصبعك فوق الخط', show: [l.ch], talk: const ['c_trace'], hear: ['n$nn']));
        // first among letters far from it, then among its sisters
        out.add(_ask(id, near: false));
        if (deep > 1) {
          final d = _dots(k.letter);
          if (d != null) out.add(d);
          out.add(_ask(id));
        }
        // the letters before it are not left behind
        if (deep > 2 && k.letter > 1) out.add(_ask('n:${_rnd.nextInt(k.letter)}'));
        out.add(_Step('say', 'قل: ${l.name}', show: [l.ch], talk: ['c_sayit', 'n$nn'], hear: ['n$nn'], answer: _bare(l.name)));
        return out;
      case KidKind.twins || KidKind.alike:
        final f = k.kind == KidKind.twins ? kKidTwins[k.n] : kKidAlikes[k.n];
        out.add(_Step('learn', k.kind == KidKind.twins ? 'رسمها واحد، والنقاط تفرّق بينها' : 'أصواتها متقاربة، فاسمع جيدًا', show: [for (final l in f) kKidLetters[l].ch], hear: [for (final l in f) KidItem('n:$l').clip], talk: [for (final l in f) KidItem('n:$l').clip]));
        for (var a = 0; a < f.length + deep - 1; a++) {
          final l = f[a % f.length];
          final it = KidItem('n:$l');
          out.add(_Step('pick', 'أين حرف ${kKidLetters[l].name}؟',
              talk: [it.askClip!], hear: [it.askClip!], answer: it.show, choices: [for (final o in f) kKidLetters[o].ch]..shuffle(_rnd), clips: {for (final o in f) kKidLetters[o].ch: KidItem('n:$o').clip}, item: 'n:$l'));
        }
        if (k.kind == KidKind.twins) {
          for (final l in ([...f]..shuffle(_rnd)).take(deep)) {
            final d = _dots(l);
            if (d != null) out.add(d);
          }
        }
        return out;
      case KidKind.forms:
        for (var l = k.n * 4; l < k.n * 4 + 4; l++) {
          final c = kKidLetters[l];
          out.add(_Step('learn', 'حرف ${c.name} في الكلمة', show: c.joins ? [c.ch, '${c.ch}ـ', 'ـ${c.ch}ـ', 'ـ${c.ch}'] : [c.ch, 'ـ${c.ch}'], talk: [KidItem('n:$l').clip, if (l == k.n * 4) 'c_forms'], hear: [KidItem('n:$l').clip], note: 'forms'));
          if (deep == 1 && l.isOdd) continue;
          final w = _wordWith(c.ch);
          if (w != null) {
            out.add(_Step('pick', 'أيّ كلمة فيها حرف ${c.name}؟', show: [c.ch], talk: const ['c_whichword'], hear: [KidItem('n:$l').clip], answer: w.$1, choices: [w.$1, ...w.$2.take(math.max(1, lv.choices - 1))]..shuffle(_rnd), item: 'n:$l'));
          }
        }
        return out;
      case KidKind.opening:
        final t = k.mark;
        final rest = [for (var o = 0; o < kKidOpenings.length; o++) KidStage(0, KidKind.opening, g: QuranData.I.gOf(kKidOpenings[o].$1, kKidOpenings[o].$2)).mark].toSet().where((x) => x != t).toList()..shuffle(_rnd);
        out.add(_Step('listen', 'تُقرأ بأسماء حروفها. استمع وردّد', show: [QuranData.I.ayahs[k.g].text], g: k.g));
        out.add(_Step('pick', 'اسمع ثم اختر ما سمعت', g: k.g, answer: t, choices: [t, ...rest.take(lv.choices - 1)]..shuffle(_rnd)));
        if (t.length > 1) out.add(_Step('order', 'رتّب الحروف كما سمعتها', show: t.split(''), g: k.g));
        return out;
      case KidKind.ayah:
        final words = QuranData.I.ayahs[k.g].text.split(' ').where((w) => _bare(w).contains(RegExp('[\u0621-\u064A]'))).toList();
        out.add(_Step('listen', 'استمع إلى الآية وردّد معها', show: words, talk: const ['c_listenayah'], g: k.g));
        if (words.length >= 3) {
          out.add(_Step('order', words.length > 8 ? 'رتّب أول الآية كما سمعتها' : 'رتّب كلمات الآية كما سمعتها', show: words.take(lv.choices == 2 ? 4 : 8).toList(), talk: const ['c_orderayah'], g: k.g));
        }
        // a word taken out of the ayah, to be put back
        if (deep > 2 && words.length >= 4) {
          var at = 1 + _rnd.nextInt(words.length - 1);
          while (words[at].contains(_silent) && at > 1) {
            at--;
          }
          final q = QuranData.I;
          final pool = <String>{for (var g = math.max(0, k.g - 12); g < math.min(q.ayahs.length, k.g + 12); g++) ...q.ayahs[g].text.split(' ').where((w) => _bare(w).length > 2 && !w.contains(_silent))}..remove(words[at]);
          final wrong = (pool.toList()..shuffle(_rnd)).where((w) => _bare(w) != _bare(words[at])).take(lv.choices - 1);
          final a = math.max(0, at - 5), b = math.min(words.length, at + 5);
          out.add(_Step('pick', 'ما الكلمة الناقصة؟', show: [[for (var w = a; w < b; w++) w == at ? 'ـــــــ' : words[w]].join(' ')], talk: const ['c_gap'], answer: words[at], choices: [words[at], ...wrong]..shuffle(_rnd)));
        }
        // then from memory: the phone listens, and counts the words it heard of the ayah
        out.add(_Step('recite', 'اقرأ الآية من حفظك', show: words, talk: const ['c_recite'], choices: QuranData.I.cleanWords(k.g), g: k.g));
        return out;
      case KidKind.link:
        final q = QuranData.I;
        final n = math.min(k.n - 1, deep == 3 ? 6 : 3);
        final from = ([for (var a = 0; a < k.n - 1; a++) a]..shuffle(_rnd)).take(n).toList()..sort();
        String brief(int g) {
          final w = q.ayahs[g].text.split(' ');
          return w.length > 9 ? '${w.take(9).join(' ')} …' : w.join(' ');
        }

        for (final a in from) {
          final g = k.g + a, right = brief(g + 1);
          final others = <String>{for (var b = 0; b < k.n; b++) if (b != a && b != a + 1) brief(k.g + b)}..remove(right);
          final wrong = (others.toList()..shuffle(_rnd)).take(lv.choices - 1).toList();
          if (wrong.isEmpty) wrong.add(brief((k.g + k.n) % q.ayahs.length));
          out.add(_Step('pick', 'ما الآية التي بعدها؟', show: [brief(g)], talk: const ['c_next'], g: g, answer: right, choices: [right, ...wrong]..shuffle(_rnd), note: 'ayat'));
        }
        // and the whole of them from memory, where it is not long
        final whole = [for (var a = 0; a < k.n; a++) ...q.cleanWords(k.g + a)];
        if (deep > 2 && whole.length <= 90) {
          out.add(_Step('recite', 'اقرأ الآيات متصلة من حفظك', show: [for (var a = 0; a < k.n; a++) '${q.ayahs[k.g + a].text} ﴿${q.ayahs[k.g + a].a}﴾'], choices: whole, g: k.g));
        }
        if (out.isEmpty) out.add(_Step('listen', 'استمع إلى الآية وردّد معها', show: [q.ayahs[k.g].text], g: k.g));
        return out;
      case KidKind.rule:
        final r = kKidRules[k.rule], nn = k.rule.toString().padLeft(2, '0');
        final rest = [for (var x = 0; x < kKidRules.length; x++) if (x != k.rule) kKidRules[x]]..shuffle(_rnd);
        out.add(_Step('rule', r.title, show: r.examples, note: r.note, talk: ['r$nn'], hear: ['r$nn']));
        final ex = r.examples[_rnd.nextInt(r.examples.length)];
        out.add(_Step('pick', 'أيّ مثال فيه ${r.title}؟', show: [r.title], plainShow: true, talk: const ['c_whichex'], answer: ex, choices: [ex, for (final o in rest.take(math.max(1, lv.choices - 1))) o.examples.first]..shuffle(_rnd)));
        final ex2 = r.examples[(r.examples.indexOf(ex) + 1) % r.examples.length];
        out.add(_Step('pick', 'ما حكم التجويد في هذا المثال؟', show: [ex2], talk: const ['c_whichrule'], answer: r.title, plainChoices: true, choices: [r.title, for (final o in rest.take(math.max(1, lv.choices - 1))) o.title]..shuffle(_rnd)));
        return out;
      case KidKind.habit:
        final h = kKidHabits[k.n], it = KidItem('h:${k.n}');
        out.add(_Step('learn', h.ask, show: [h.answer], talk: [it.askClip!, it.clip], hear: [it.clip], note: h.from));
        out.add(_ask(it.key));
        out.add(_Step('say', 'قلها أنت', show: [h.answer], talk: ['c_sayit', it.clip], hear: [it.clip], answer: _bare(h.answer)));
        return out;
      case KidKind.pair || KidKind.word:
        final pair = k.kind == KidKind.pair;
        final it = KidItem(pair ? 'p:${k.word}' : 'w:${k.word}');
        final ps = pair ? kidPieces(it.show) : kidParts(it.show);
        // the parts that have a sound of their own are heard one by one, then the whole
        final parts = [for (final p in ps) _partClip(p)];
        out.add(_Step('learn', pair ? 'حرفان نقرؤهما معًا' : 'هذه الحروف صارت كلمة', show: [...ps, it.show], talk: [if (!parts.contains(null)) for (final c in parts) c!, it.clip], hear: [it.clip], clips: {it.show: it.clip, for (final (x, c) in parts.indexed) if (c != null) ps[x]: c}));
        for (var a = 0; a < math.max(1, deep - 1); a++) {
          out.add(_ask(it.key, near: a > 0 || deep > 1));
        }
        out.add(_Step('order', pair ? 'اسمع ثم رتّب الحرفين' : 'اسمع الكلمة ثم ركّبها من حروفها', show: ps, talk: ['c_build', it.clip], hear: [it.clip], note: 'join', item: it.key));
        if (deep > 2 && k.word > 0) out.add(_ask('w:${_rnd.nextInt(k.word)}'));
        out.add(_Step('say', pair ? 'اقرأ الحرفين معًا' : 'اقرأ الكلمة', show: [it.show], talk: const ['c_readit'], hear: [it.clip], answer: _bare(it.show)));
        return out;
      case KidKind.line:
        final it = KidItem('l:${k.n}');
        final ws = it.show.split(' ');
        out.add(_Step('learn', 'نقرأ جملة', show: [it.show], talk: [it.clip], hear: [it.clip]));
        if (deep > 1) out.add(_ask(it.key));
        // the prayer upon the Prophet stays with his name
        final parts = <String>[];
        for (final w in ws) {
          w == 'ﷺ' ? parts[parts.length - 1] += ' ﷺ' : parts.add(w);
        }
        out.add(_Step('order', 'رتّب الكلمات', show: parts, talk: ['c_buildline', it.clip], hear: [it.clip], note: 'words', item: it.key));
        if (deep > 2 && k.n > 0) out.add(_ask('l:${_rnd.nextInt(k.n)}'));
        out.add(_Step('say', 'اقرأ الجملة', show: [it.show], talk: const ['c_readit'], hear: [it.clip], answer: _bare(it.show).replaceAll('ﷺ', '').replaceAll('  ', ' ')));
        return out;
      case KidKind.sound:
        final snd = kKidSounds[k.sound];
        final l = kKidLetters[k.letter];
        final forms = snd.forms(l.ch);
        final keys = [for (var f = 0; f < forms.length; f++) 's:${k.sound}:${k.letter}:$f'];
        final clips = [for (final x in keys) KidItem(x).clip];
        out.add(_Step('learn', '${snd.title}: ${snd.note}', show: forms, talk: [if (k.letter % 7 == 0) 'd${k.sound}', ...clips], hear: clips, clips: {for (final (x, f) in forms.indexed) f: clips[x]}));
        if (forms.length == 1) {
          for (var a = 0; a < deep; a++) {
            out.add(_ask(keys.first, near: a > 0));
          }
        } else {
          for (final x in deep == 1 ? (keys.toList()..shuffle(_rnd)).take(2) : keys) {
            out.add(_ask(x));
          }
        }
        // a sound learnt before comes in among the new
        if (deep > 2 && k.sound > 0) out.add(_ask('s:${const [0, 0, 1, 2, 6, 4, 3, 5][k.sound]}:${k.letter}:0'));
        out.add(_Step('say', 'انطق كما سمعت', show: forms, talk: ['c_sayit', ...clips], hear: clips, clips: {for (final (x, f) in forms.indexed) f: clips[x]}, answer: _bare(forms.first)));
        return out;
    }
  }

  /// The recording of a part of a word that is itself a sound of the road: a letter with its vowel, or lengthened.
  static String? _partClip(String p) {
    for (final s in const [0, 1, 2]) {
      for (var l = 0; l < 28; l++) {
        if (kKidSounds[s].forms(kKidLetters[l].ch).first == p) return KidItem('s:$s:$l:0').clip;
      }
    }
    for (var l = 0; l < 28; l++) {
      final f = kKidSounds[6].forms(kKidLetters[l].ch).indexOf(p);
      if (f >= 0) return KidItem('s:6:$l:$f').clip;
    }
    return null;
  }

  /// A word of the short surahs that holds the letter, and three that do not.
  (String, List<String>)? _wordWith(String ch) {
    final q = QuranData.I;
    final from = q.surahStart[93], to = q.ayahs.length;
    String? has;
    final not = <String>[];
    for (var k = 0; k < 500 && (has == null || not.length < 3); k++) {
      final g = from + _rnd.nextInt(to - from);
      for (final w in q.ayahs[g].text.split(' ')) {
        final b = _bare(w);
        if (b.length < 3 || b.length > 7 || !b.contains(RegExp('^[\u0621-\u064A]+\$'))) continue;
        if (b.contains(ch)) {
          has ??= w;
        } else if (not.length < 3 && !not.contains(w)) {
          not.add(w);
        }
      }
    }
    return has == null || not.isEmpty ? null : (has, not);
  }

  // ── going through it

  _Step get step => steps[_i];

  void _enter() {
    if (!mounted || _finished) return;
    _picked = null;
    _chosen = null;
    _right = false;
    _heard = 0;
    _said = '';
    _tries = 0;
    _traced = false;
    _noSound = false;
    _placed.clear();
    final s = step;
    if (s.kind == 'order') {
      _order = [for (var k = 0; k < s.show.length; k++) k]..shuffle(_rnd);
      // never already in its place
      if (_order.length > 1 && [for (var k = 0; k < _order.length; k++) _order[k] == k].every((x) => x)) _order = _order.reversed.toList();
    }
    setState(() {});
    if (KidsStore.debugOn) return;
    _open(s);
  }

  Future<void> _open(_Step s) async {
    final first = _i == 0 && (_exam || stage.kind == KidKind.review);
    final ok = await KidsVoice.I.say([if (first) _exam ? 'c_test' : 'c_review', ...s.talk]);
    // the ayah a step stands on is heard after the teacher's word
    if (ok && mounted && step == s && s.g >= 0 && (s.kind == 'pick' || s.kind == 'listen')) await _hear();
  }

  /// The speaker: what the step is about, said again.
  Future<void> _hear() async {
    if (KidsStore.debugOn) return;
    final s = step;
    if (s.g >= 0) {
      final ok = await KidsVoice.I.ayah(s.g);
      if (!mounted || step != s) return;
      // a hearing counts when the ayah has been heard to its end, not when the button is pressed; an ayah is
      // never read by a machine's voice, so without the internet the child may go on
      setState(() => ok ? _heard++ : _noSound = _noSound || KidsVoice.I.needNet);
      return;
    }
    await KidsVoice.I.say(s.hear);
  }

  /// One piece alone (a letter with its sound, a choice), said when it is touched.
  Future<void> _sayOne(String shown) async {
    HapticFeedback.selectionClick();
    if (KidsStore.debugOn) return;
    final c = step.clips[shown];
    if (c != null) await KidsVoice.I.say([c]);
  }

  /// An example of a rule is heard as it is recited: the ayah it stands in.
  Future<void> _example(String e) async {
    HapticFeedback.selectionClick();
    if (KidsStore.debugOn) return;
    final want = normalizeAr(e);
    final q = QuranData.I;
    for (var g = q.ayahs.length - 1; g >= 0; g--) {
      if (' ${q.cleanWords(g).join(' ')} '.contains(' $want ')) {
        await KidsVoice.I.ayah(g);
        return;
      }
    }
  }

  void _next() {
    if (!KidsStore.debugOn) KidsVoice.I.hush();
    if (_i + 1 < steps.length) {
      _i++;
      _enter();
      return;
    }
    _finish();
  }

  void _finish() {
    final st = KidsStore.I;
    if (_exam) {
      final pct = _asked == 0 ? 100 : (100 * _rightOnes / _asked).round();
      if (pct < lv.pass) {
        if (!KidsStore.debugOn) KidsVoice.I.say(const ['c_fail']);
        setState(() {
          _finished = true;
          _failed = true;
        });
        return;
      }
      // passed before its stages were gone through: they are left open behind him
      if (widget.index > st.current) st.leap(widget.index);
      _goal = st.finish(stage, pct >= 95 ? 3 : (pct >= 85 ? 2 : 1));
    } else if (!_daily) {
      _goal = st.finish(stage, _mistakes == 0 ? 3 : (_mistakes <= 2 ? 2 : 1));
    }
    HapticFeedback.mediumImpact();
    if (!KidsStore.debugOn) KidsVoice.I.say([_exam ? 'c_pass' : 'c_done', if (_goal) 'c_goal' else if (stage.gift && !_daily) 'c_gift']);
    setState(() => _finished = true);
  }

  /// The choice under the finger, not yet confirmed.
  String? _chosen;

  /// A choice is touched: it is marked and said, and counts only when the child confirms it.
  void _choose(String c) {
    if (_right || (_exam && _picked != null)) return;
    setState(() {
      _chosen = c;
      _picked = null;
    });
    // in a test the choices keep silent: what they say would give the answer away
    if (!_exam) _sayOne(c);
  }

  /// After a good answer: a word from the teacher, then what comes next.
  Future<void> _praise(_Step s) async {
    if (KidsStore.debugOn) {
      Timer(const Duration(milliseconds: 750), () {
        if (mounted && step == s) _next();
      });
      return;
    }
    await Future.wait([
      Future<void>.delayed(const Duration(milliseconds: 750)),
      Future.any([KidsVoice.I.say(['c_good${_rnd.nextInt(5)}']), Future<void>.delayed(const Duration(milliseconds: 2600))]),
    ]);
    if (mounted && !_finished && step == s) _next();
  }

  void _pick(String c) {
    if (_right || (_exam && _picked != null)) return;
    final s = step;
    final ok = c == s.answer;
    final first = _tries == 0;
    setState(() {
      _picked = c;
      _chosen = null;
      _right = ok;
      _tries++;
    });
    if (first && !s.again) {
      _asked++;
      if (ok) _rightOnes++;
      if (s.item.isNotEmpty) ok ? KidsStore.I.knew(s.item) : KidsStore.I.missed(s.item);
      // missed: it comes back at the end of the lesson
      if (!ok && lv.again && !_exam && steps.length < 40) steps.add(s.once());
    }
    if (ok) {
      HapticFeedback.lightImpact();
      _praise(s);
    } else {
      _mistakes++;
      HapticFeedback.heavyImpact();
      if (_exam) {
        // in a test there is one answer; the right one shows, and it goes on
        Timer(const Duration(milliseconds: 1300), () {
          if (mounted && step == s) _next();
        });
      } else if (!KidsStore.debugOn) {
        KidsVoice.I.say(['c_again${_rnd.nextInt(2)}', if (s.g < 0) ...s.hear]);
      }
    }
  }

  void _place(int k) {
    final want = _placed.length;
    if (step.show[k] == step.show[want]) {
      // the same word twice in an ayah: either of them is right
      setState(() => _placed.add(k));
      HapticFeedback.selectionClick();
      if (_placed.length == step.show.length) {
        setState(() => _right = true);
        _praise(step);
      }
    } else {
      _mistakes++;
      if (step.item.isNotEmpty && _tries++ == 1) KidsStore.I.missed(step.item);
      HapticFeedback.heavyImpact();
      setState(() => _picked = '$k');
      Timer(const Duration(milliseconds: 450), () {
        if (mounted) setState(() => _picked = null);
      });
    }
  }

  Future<void> _listen() async {
    if (_listening) {
      await _stt.stop();
      return;
    }
    await KidsVoice.I.hush();
    try {
      _sttReady = _sttReady ||
          await _stt.ready(
            onError: (_) {
              if (mounted) setState(() => _listening = false);
            },
            onStatus: (s) {
              if ((s == 'done' || s == 'notListening') && mounted) setState(() => _listening = false);
            },
          );
    } catch (_) {
      _sttReady = false;
    }
    if (!_sttReady) {
      if (mounted) {
        setState(() => _tries = 9);
        toast(context, tr('لم يُسمح بالميكروفون؛ انطقها بصوتك ثم اضغط «نطقتُها»'));
      }
      return;
    }
    setState(() {
      _listening = true;
      _said = '';
    });
    final s = step;
    try {
      await _stt.listen(
        onResult: (r) {
          if (!mounted || step != s) return;
          final heard = _bare(r.recognizedWords);
          setState(() => _said = r.recognizedWords);
          final want = s.answer;
          var hit = false;
          if (s.kind == 'recite') {
            // the words of the ayah heard in their order: seven of every ten are enough for a child, and at the
            // strong level more is asked
            final said = normalizeAr(r.recognizedWords).split(' ').where((w) => w.isNotEmpty).toList();
            var k = 0, got = 0;
            for (final w in s.choices) {
              final at = said.indexOf(w, k);
              if (at >= 0) {
                got++;
                k = at + 1;
              }
            }
            hit = s.choices.isNotEmpty && got >= (s.choices.length * (lv.gate ? 0.85 : 0.7)).ceil();
          } else if (want.contains(' ')) {
            final said = heard.split(' ').toSet(), ws = want.split(' ');
            hit = ws.where(said.contains).length >= (ws.length * 0.7).ceil();
          } else {
            hit = heard.replaceAll(' ', '').contains(want) || (want.isNotEmpty && heard.split(' ').any((w) => w.isNotEmpty && w[0] == want[0] && (w.length - want.length).abs() <= 1));
          }
          if (hit && !_right) {
            setState(() => _right = true);
            _stt.stop();
            HapticFeedback.lightImpact();
            Timer(const Duration(milliseconds: 500), () {
              if (mounted && step == s) _praise(s);
            });
          } else if (r.finalResult && !_right) {
            setState(() => _tries++);
          }
        },
        localeId: 'ar_SA',
        listenFor: Duration(seconds: s.kind == 'recite' ? 8 + s.choices.length * 2 : 6 + s.answer.split(' ').length),
        pauseFor: Duration(seconds: s.kind == 'recite' ? 4 : 3),
      );
    } catch (_) {
      // a phone with no speech service of its own: the listening ends quietly instead of a fault
      if (mounted) setState(() => _listening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(tr(stage.title), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.5],
            colors: [Color.alphaBlend(tone.withValues(alpha: isDark(context) ? 0.15 : 0.09), page), page],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              // on a tablet the lesson keeps the width of a page
              constraints: const BoxConstraints(maxWidth: 620),
              child: _finished
                  ? _Done(
                      stage: stage,
                      tone: tone,
                      stars: KidsStore.I.stars[stage.id] ?? 3,
                      daily: _daily,
                      goal: _goal,
                      failed: _failed,
                      score: _asked == 0 ? 100 : (100 * _rightOnes / _asked).round(),
                      need: lv.pass,
                      building: _daily ? -1 : cityKind(widget.index, stage.gift),
                      hasNext: !_daily && widget.index + 1 < KidsStore.I.road.length,
                      onAgain: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => KidsLesson(index: widget.index))),
                      onNext: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => KidsLesson(index: KidsStore.I.lv.gate && KidsStore.I.due.isNotEmpty ? -1 : widget.index + 1))),
                    )
                  : Column(children: [
                      const _NetNote(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                        child: Row(children: [
                          for (var k = 0; k < steps.length; k++)
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 260),
                                height: 8,
                                margin: EdgeInsets.symmetric(horizontal: steps.length > 10 ? 1.5 : 3),
                                decoration: BoxDecoration(color: k < _i ? tone : tone.withValues(alpha: k == _i ? 0.50 : 0.16), borderRadius: BorderRadius.circular(4)),
                              ),
                            ),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 4),
                        child: Text(tr(step.prompt), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.55)),
                      ),
                      Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 240), child: KeyedSubtree(key: ValueKey(_i), child: _body(context)))),
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _speaker({double size = 64}) => Pulse(
        low: 0.92,
        child: GestureDetector(onTap: _hear, child: _KidRound(Sf.volume_up_rounded, tone, size: size)),
      );

  /// The microphone: the stage's colour while it waits, red while it listens, green when it heard right.
  Widget _mic(double size) => Pulse(
        low: 0.92,
        child: GestureDetector(
          onTap: _listen,
          child: _KidRound(_right ? Sf.check_rounded : Sf.mic_rounded, _right ? _kGreen : (_listening ? _kRed : tone), size: _listening ? size * 1.1 : size, glow: _listening),
        ),
      );

  /// What stands above scrolls where the phone is small, and stands in the middle where it is not.
  Widget _middle(Widget child, {double side = 18}) => Expanded(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: box.maxWidth - side * 2), child: Center(child: child)),
          ),
        ),
      );

  Widget _nextBar({String label = 'التالي', bool on = true, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
        child: Opacity(opacity: on ? 1 : 0.4, child: _KidButton(label: tr(label), tone: tone, onTap: on ? (onTap ?? _next) : null)),
      );

  /// The line under the microphone, and the way on when the phone did not hear.
  List<Widget> _afterMic(String idle, String miss, String done) => [
        const SizedBox(height: 8),
        SizedBox(
          height: 26,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _right ? tr('أحسنت') : (_listening ? tr('أسمعك…') : (_tries > 0 ? tr(miss) : tr(idle))),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _right ? _kGreen : softInk(context)),
            ),
          ),
        ),
        // the phone does not always hear a small child: after a try he may go on by himself, and the little one at
        // the light level at once
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
          child: Opacity(
            opacity: (_tries > 0 || lv.asks == 1) && !_right ? 1 : 0,
            child: IgnorePointer(ignoring: !((_tries > 0 || lv.asks == 1) && !_right), child: SoftButton(label: tr(done), soft: true, onTap: _next)),
          ),
        ),
      ];

  Widget _body(BuildContext context) {
    final s = step;
    final b = _toneInk(context, tone);
    final low = MediaQuery.of(context).size.height < 640;
    switch (s.kind) {
      case 'learn':
        final one = s.show.length == 1;
        final forms = s.note == 'forms';
        final long = one && !s.show.first.startsWith('#') && s.show.first.length > 9;
        return Column(children: [
          _middle(Column(mainAxisSize: MainAxisSize.min, children: [
            SoftCard(
              radius: 34,
              tint: tone,
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
              // a touch on the letter, or on one of its sounds, says that one alone
              child: one || forms
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _hear,
                      child: long
                          ? Padding(padding: const EdgeInsets.only(top: 14), child: Text(s.show.first, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(34, color: _ink(context), height: 1.9)))
                          : ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 170),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                // a letter with its vowel needs more room over it
                                child: _Glyph(s.show.first, size: low ? 100 : 138, color: s.show.first.startsWith('#') ? b : _ink(context), height: s.show.first.length > 1 ? 1.75 : 1.35),
                              ),
                            ),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                        for (final (k, f) in s.show.indexed)
                          Pulse(
                            low: 0.94,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => s.clips.containsKey(f) ? _sayOne(f) : (stage.kind == KidKind.twins || stage.kind == KidKind.alike ? KidsVoice.I.say([s.hear[k]]) : _hear()),
                              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _Glyph(f, size: 76, color: _ink(context))),
                            ),
                          ),
                      ]),
                    ),
            ),
            if (forms) ...[
              const SizedBox(height: 14),
              Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 10, runSpacing: 10, children: [
                for (var k = 1; k < s.show.length; k++)
                  Container(
                    width: 74,
                    padding: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: _toneFace(context, _hue(k)), borderRadius: BorderRadius.circular(18), border: Border.all(color: _hue(k).withValues(alpha: 0.32))),
                    child: Column(children: [
                      Text(s.show[k], style: _quran(36, color: _ink(context), height: 1.5)),
                      Text(tr(s.show.length == 2 ? 'في الآخر' : const ['', 'في الأول', 'في الوسط', 'في الآخر'][k]), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _toneInk(context, _hue(k)))),
                    ]),
                  ),
              ]),
            ],
            if (stage.kind == KidKind.habit && s.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(tr(s.note), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
            ],
          ])),
          _speaker(size: low ? 58 : 70),
          const SizedBox(height: 6),
          Text(tr('اضغط لتسمع'), style: TextStyle(fontSize: 13, color: softInk(context))),
          _nextBar(),
        ]);
      case 'trace':
        return Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 10, 26, 6),
              child: _Trace(
                key: ValueKey('trace$_i'),
                text: s.show.first,
                tone: tone,
                need: const [70, 80, 88][KidsStore.I.level],
                onDone: () {
                  setState(() {
                    _traced = true;
                    _right = true;
                  });
                  _praise(s);
                },
              ),
            ),
          ),
          SizedBox(height: 26, child: _traced ? Text(tr('أحسنت'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _kGreen)) : null),
          // a child who cannot yet hold his finger to the line is not kept here
          Padding(padding: const EdgeInsets.fromLTRB(24, 4, 24, 12), child: SoftButton(label: tr('التالي'), soft: true, onTap: _next)),
        ]);
      case 'rule':
        return Column(children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Column(children: [
                SoftCard(
                  radius: 26,
                  tint: tone,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Text(tr(s.note), textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 2.0, color: _ink(context), fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 16),
                Text(tr('أمثلة من القرآن، اضغط المثال لتسمع آيته'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: b)),
                const SizedBox(height: 8),
                for (final (k, e) in s.show.indexed)
                  Pulse(
                    low: 0.97,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _example(e),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.only(bottom: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _toneFace(context, _hue(k + 1)), borderRadius: BorderRadius.circular(22), border: Border.all(color: _hue(k + 1).withValues(alpha: 0.32))),
                        child: Text(e, textDirection: TextDirection.rtl, style: _quran(36, color: _ink(context), height: 1.9)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          _speaker(size: 56),
          _nextBar(),
        ]);
      case 'recite':
        return Column(children: [
          // the ayah stays covered while he reads from memory, and shows when he has read it
          _middle(
              _right || _tries > 1
                  ? Text(s.show.join(' '), textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(s.show.length > 14 || stage.kind == KidKind.link ? 26 : 34, color: _ink(context), height: 2.1))
                  : Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                      Text(s.show.first.split(' ').first, style: _quran(40, color: softInk(context), height: 2.0)),
                      Text('  ...', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: softInk(context))),
                    ]),
              side: 22),
          _mic(low ? 92 : 116),
          ..._afterMic('اضغط ثم اقرأ', 'لم أسمعها كاملة، حاول مرة أخرى', 'قرأتُها'),
        ]);
      case 'pick':
        // letters and shapes stand in keys two by two; words and sentences each on a line of its own
        final wide = s.plainChoices || s.note == 'ayat' || s.choices.any((c) => !c.startsWith('#') && _bare(c).length > 5) || stage.kind == KidKind.forms || (stage.kind == KidKind.rule);
        final ayat = s.note == 'ayat';
        return Column(children: [
          _middle(
            Column(mainAxisSize: MainAxisSize.min, children: [
              if (s.show.isEmpty)
                _speaker(size: low ? 54 : 64)
              else if (s.plainShow)
                Text(tr(s.show.first), textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.5, color: b))
              else
                GestureDetector(behavior: HitTestBehavior.opaque, onTap: _hear, child: Text(s.show.first, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(ayat ? 25 : (s.show.first.length > 24 ? 27 : (s.show.first.length > 6 ? 42 : 62)), color: b, height: 1.7))),
              SizedBox(height: low ? 10 : 22),
              LayoutBuilder(builder: (context, box) {
                final cell = math.min(150.0, (box.maxWidth - 16) / 2);
                return Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, textDirection: TextDirection.rtl, children: [
                  for (final (k, c) in s.choices.indexed)
                    Pulse(
                      low: 0.94,
                      child: GestureDetector(
                        onTap: () => _choose(c),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: wide ? double.infinity : cell,
                          height: wide ? null : cell * (low ? 0.72 : 0.86),
                          constraints: wide ? BoxConstraints(minHeight: low ? 62 : 74) : null,
                          alignment: Alignment.center,
                          padding: wide ? const EdgeInsets.fromLTRB(14, 2, 14, 10) : const EdgeInsets.only(bottom: 10),
                          // every choice has a colour of its own, and stands up from the page like a key
                          decoration: () {
                            final shown = _picked == c || (_exam && _picked != null && c == s.answer);
                            final col = shown ? (c == s.answer ? _kGreen : _kRed) : _hue(k);
                            return BoxDecoration(
                              color: _toneFace(context, col, shown || _chosen == c ? 1.9 : 1),
                              borderRadius: BorderRadius.circular(wide ? 22 : 28),
                              border: Border.all(color: shown ? col : col.withValues(alpha: _chosen == c ? 1 : 0.45), width: shown || _chosen == c ? 3 : 1.5),
                              boxShadow: [BoxShadow(color: col.withValues(alpha: isDark(context) ? 0.55 : 0.45), offset: const Offset(0, 5))],
                            );
                          }(),
                          child: s.plainChoices
                              ? Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr(c), textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.5, color: _ink(context))))
                              : wide
                                  ? Text(c, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(ayat ? 22 : (c.length > 26 ? 23 : (c.length > 14 ? 28 : 36)), color: _ink(context), height: 1.7))
                                  : FittedBox(fit: BoxFit.scaleDown, child: _Glyph(c, size: c.startsWith('#') ? cell * 0.42 : 62, color: _ink(context))),
                        ),
                      ),
                    ),
                ]);
              }),
              const SizedBox(height: 12),
            ]),
            side: 20,
          ),
          SizedBox(
            height: 30,
            child: _picked == null
                ? null
                : Text(tr(_right ? 'أحسنت' : (_exam ? 'الصواب بالأخضر' : 'حاول مرة أخرى')), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.4, color: _right ? _kGreen : _kRed)),
          ),
          _nextBar(
              label: 'تأكيد',
              on: _chosen != null,
              // a second press as the first is being taken finds nothing chosen any more
              onTap: () {
                final c = _chosen;
                if (c != null) _pick(c);
              }),
        ]);
      case 'say':
        final long = s.show.length == 1 && s.show.first.length > 9;
        return Column(children: [
          _middle(Column(mainAxisSize: MainAxisSize.min, children: [
            if (long)
              Text(s.show.first, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(34, color: _ink(context), height: 1.9))
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.rtl, children: [
                  for (final f in s.show)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => s.clips.containsKey(f) ? _sayOne(f) : _hear(),
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(f, style: _quran(s.show.length == 1 ? (low ? 88 : 116) : 64, color: _ink(context), height: 1.45))),
                    ),
                ]),
              ),
            const SizedBox(height: 6),
            _speaker(size: 52),
          ])),
          _mic(low ? 92 : 116),
          SizedBox(height: 20, child: _said.isEmpty ? null : Text(_said, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: softInk(context)))),
          ..._afterMic('اضغط ثم انطق', 'لم أسمعها جيدًا، حاول مرة أخرى', 'نطقتُها'),
        ]);
      case 'listen':
        final want = lv.hear, enough = _heard >= want || _noSound;
        return Column(children: [
          _middle(Text(s.show.join(' '), textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(s.show.length > 14 ? 28 : 36, color: _ink(context), height: 2.1)), side: 22),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < want; k++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 5),
                width: 14,
                height: 14,
                decoration: BoxDecoration(shape: BoxShape.circle, color: k < _heard ? tone : tone.withValues(alpha: 0.18)),
              ),
          ]),
          const SizedBox(height: 12),
          Pulse(low: 0.92, child: GestureDetector(onTap: _hear, child: _KidRound(Sf.play_arrow_rounded, tone, size: 76))),
          const SizedBox(height: 6),
          Text(tr(_heard >= want ? 'أعد الاستماع متى شئت' : 'اضغط لتسمع الآية'), style: TextStyle(fontSize: 13, color: softInk(context))),
          _nextBar(on: enough),
        ]);
      default: // order
        final join = s.note == 'join', words = s.note == 'words';
        return Column(children: [
          _middle(Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              constraints: BoxConstraints(minHeight: low ? 90 : 126),
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _toneFace(context, _right ? _kGreen : tone, 0.7),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _right ? _kGreen : tone.withValues(alpha: 0.35), width: _right ? 2.5 : 1.5),
              ),
              child: Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 8, children: [
                // the pieces all in place join into the word itself
                if (_right && join)
                  Text(s.show.join(), style: _quran(54, color: _ink(context), height: 1.5))
                else
                  for (final k in _placed) Text(s.show[k], textDirection: TextDirection.rtl, style: _quran(words ? 28 : 32, color: _ink(context), height: 1.8)),
              ]),
            ),
            SizedBox(height: low ? 14 : 26),
            Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 10, runSpacing: 10, children: [
              for (final (h, k) in _order.indexed)
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _placed.contains(k) ? 0 : 1,
                  child: IgnorePointer(
                    ignoring: _placed.contains(k),
                    child: Pulse(
                      low: 0.94,
                      child: GestureDetector(
                        onTap: () => _place(k),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          decoration: BoxDecoration(
                            color: _toneFace(context, _picked == '$k' ? _kRed : _hue(h)),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _picked == '$k' ? _kRed : _hue(h).withValues(alpha: 0.45), width: 1.5),
                            boxShadow: [BoxShadow(color: (_picked == '$k' ? _kRed : _hue(h)).withValues(alpha: isDark(context) ? 0.55 : 0.45), offset: const Offset(0, 4))],
                          ),
                          child: Text(s.show[k], textDirection: TextDirection.rtl, style: _quran(28, color: _ink(context), height: 1.9)),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
          ])),
          _speaker(size: low ? 54 : 66),
          const SizedBox(height: 6),
          Text(tr('اسمعها مرة أخرى'), style: TextStyle(fontSize: 12.5, color: softInk(context))),
          const SizedBox(height: 14),
        ]);
    }
  }
}

class _Done extends StatelessWidget {
  final KidStage stage;
  final int stars;
  final bool hasNext, daily, goal, failed;

  /// The test's result out of a hundred, and what passes it.
  final int score, need;

  /// What was built in the city for this stage; -1 for nothing.
  final int building;
  final VoidCallback onNext, onAgain;
  final Color tone;
  const _Done({required this.stage, required this.tone, required this.stars, required this.hasNext, required this.onNext, required this.onAgain, this.daily = false, this.goal = false, this.failed = false, this.score = 100, this.need = 70, this.building = -1});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      if (!failed) const Positioned.fill(child: IgnorePointer(child: _Confetti())),
      _page(context),
    ]);
  }

  Widget _page(BuildContext context) {
    final low = MediaQuery.of(context).size.height < 640;
    final test = stage.kind == KidKind.test;
    return Column(children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 16), minWidth: box.maxWidth - 48),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (failed) ...[
                  ProgressRing(value: score / 100, size: 120, stroke: 11, alive: false, color: _kTones[4], child: Text('$score%', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800))),
                  const SizedBox(height: 20),
                  Text(tr(score >= need - 20 ? 'قاربتَ!' : 'نحاول مرة أخرى'), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _toneInk(context, tone))),
                  const SizedBox(height: 6),
                  Text('${tr('النجاح في هذا الاختبار من')} $need%. ${tr('راجع ما أخطأت فيه، ثم أعد الاختبار.')}', textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, height: 1.8, color: softInk(context))),
                ] else ...[
                  if (!daily)
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var k = 0; k < 3; k++)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(milliseconds: 380 + k * 160),
                          curve: Curves.easeOutBack,
                          builder: (_, v, child) => Transform.scale(scale: v, child: child),
                          child: Padding(
                            padding: EdgeInsets.only(left: 5, right: 5, bottom: k == 1 ? 18 : 0),
                            child: Icon(k < stars ? Sf.star_rounded : Sf.star_border_rounded, size: (k == 1 ? 78 : 60) * (low ? 0.8 : 1), color: k < stars ? const Color(0xFFF0B429) : softInk(context).withValues(alpha: 0.4)),
                          ),
                        ),
                    ]),
                  const SizedBox(height: 12),
                  Text(tr('أحسنت'), style: TextStyle(fontSize: 31, fontWeight: FontWeight.w800, height: 1.4, color: _toneInk(context, tone))),
                  Text(
                    test ? '${tr('نجحت في الاختبار')} • $score%' : (daily ? tr('راجعتَ ما أخطأت فيه') : (stage.kind == KidKind.habit ? tr('تعلّمت عادة طيبة') : tr('أتممت') + ' ${tr(stage.title)}')),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontSize: 16, height: 1.7, color: softInk(context)),
                  ),
                  if (building >= 0) ...[
                    const SizedBox(height: 12),
                    // what this stage built rises from the ground
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => ClipRect(child: Align(alignment: Alignment.bottomCenter, heightFactor: v.clamp(0.0, 1.0), child: child)),
                      child: CityPiece(kind: building, built: true, tone: tone, size: low ? 104 : 150),
                    ),
                    Text(tr(building == 10 ? 'بُني مسجد في مدينتك' : 'كبرت مدينتك'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.7)),
                  ],
                  if (goal)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(tr('أتممت هدف اليوم'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kGreen)),
                    ),
                ],
              ]),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
        child: failed
            ? _KidButton(label: tr('أعد الاختبار'), tone: tone, onTap: onAgain)
            : _KidButton(label: tr(hasNext ? 'المرحلة التالية' : 'تمّ'), tone: tone, onTap: hasNext ? onNext : () => Navigator.pop(context)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
        child: SoftButton(label: tr('العودة إلى الطريق'), soft: true, onTap: () => Navigator.pop(context)),
      ),
    ]);
  }
}

/// Small coloured pieces falling once over the page of a finished stage: rounds and short bars only.
class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ConfettiPaint(_c));
}

class _ConfettiPaint extends CustomPainter {
  final Animation<double> t;
  _ConfettiPaint(this.t) : super(repaint: t);
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(41);
    final v = t.value;
    for (var k = 0; k < 46; k++) {
      final x = r.nextDouble() * size.width, late = r.nextDouble() * 0.35, speed = 0.75 + r.nextDouble() * 0.6;
      final sway = r.nextDouble() * 6.28, big = 5 + r.nextDouble() * 6, bar = r.nextBool();
      final color = _kTones[k % _kTones.length];
      final p = ((v - late) / (1 - late)).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final y = -20 + p * speed * (size.height * 0.80);
      final paint = Paint()..color = color.withValues(alpha: (1 - p * p) * 0.95);
      canvas.save();
      canvas.translate(x + math.sin(sway + p * 7) * 14, y);
      canvas.rotate(sway + p * 5);
      if (bar) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: big * 1.7, height: big * 0.62), const Radius.circular(3)), paint);
      } else {
        canvas.drawCircle(Offset.zero, big * 0.46, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPaint o) => false;
}

// ───────────────────────────── the parent's corner

/// Asks for the parent's code. True when the right code was entered (or reset through the account).
Future<bool> askKidsCode(BuildContext context, String title) async {
  final v = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CodePad(title: title, check: KidsStore.I.code, forgot: true),
  );
  return v == KidsStore.I.code || v == 'reset';
}

class _CodePad extends StatefulWidget {
  final String title;

  /// The code that must be matched; empty when a new code is being chosen.
  final String check;
  final bool forgot;
  const _CodePad({required this.title, this.check = '', this.forgot = false});
  @override
  State<_CodePad> createState() => _CodePadState();
}

class _CodePadState extends State<_CodePad> {
  String _v = '';
  bool _bad = false, _busy = false;

  void _tap(String d) {
    if (_v.length >= 4) return;
    setState(() {
      _v += d;
      _bad = false;
    });
    if (_v.length < 4) return;
    if (widget.check.isEmpty || _v == widget.check) {
      Navigator.pop(context, _v);
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _bad = true;
        _v = '';
      });
    }
  }

  Future<void> _forgot() async {
    final st = KidsStore.I;
    if (st.owner.isEmpty) {
      toast(context, tr('لم يُربط حساب عند وضع الرمز'));
      return;
    }
    setState(() => _busy = true);
    final err = defaultTargetPlatform == TargetPlatform.iOS ? await Cloud.I.signInApple() : await Cloud.I.signIn();
    if (!mounted) return;
    setState(() => _busy = false);
    if (err == null && Cloud.I.email.toLowerCase() == st.owner) {
      st.setCode('');
      toast(context, tr('أُزيل الرمز. ضع رمزًا جديدًا من «وليّ الأمر»'));
      Navigator.pop(context, 'reset');
    } else {
      toast(context, err ?? tr('ليس هذا الحساب الذي رُبط بالرمز'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    Widget key(String d) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Pulse(
              low: 0.93,
              child: GestureDetector(
                onTap: () => _tap(d),
                child: Container(
                  height: 62,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(20)),
                  child: Text(d, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
        );
    return Container(
      decoration: BoxDecoration(color: isDark(context) ? const Color(0xFF060608) : const Color(0xFFF2F2F7), borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      padding: EdgeInsets.fromLTRB(22, 18, 22, MediaQuery.of(context).padding.bottom + 16),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < 4; k++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 16,
                height: 16,
                decoration: BoxDecoration(shape: BoxShape.circle, color: k < _v.length ? b : Colors.transparent, border: Border.all(color: _bad ? _kRed : b, width: 2)),
              ),
          ]),
          SizedBox(height: 28, child: Center(child: _bad ? Text(tr('الرمز غير صحيح'), style: const TextStyle(color: _kRed, fontSize: 13.5, fontWeight: FontWeight.w700)) : null)),
          for (final r in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']]) Row(children: [for (final d in r) key(d)]),
          Row(children: [
            Expanded(
              child: widget.forgot
                  ? TextButton(onPressed: _busy ? null : _forgot, child: Text(tr('نسيت الرمز'), style: TextStyle(color: b, fontWeight: FontWeight.w700, fontSize: 14)))
                  : const SizedBox(),
            ),
            key('0'),
            Expanded(
              child: TextButton(
                onPressed: () => setState(() => _v = _v.isEmpty ? '' : _v.substring(0, _v.length - 1)),
                child: Text(tr('مسح'), style: TextStyle(color: b, fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class KidsParent extends StatefulWidget {
  const KidsParent({super.key});
  @override
  State<KidsParent> createState() => _KidsParentState();
}

class _KidsParentState extends State<KidsParent> {
  Future<void> _pickReciter() async {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(tr('قارئ الآيات'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          for (final r in kKidReciters)
            ListTile(
              title: Text(tr(r.$2), style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: r.$1 == KidsStore.I.reciter ? Icon(Sf.check_rounded, color: brownOf(c)) : null,
              onTap: () => Navigator.pop(c, r.$1),
            ),
          const SizedBox(height: 10),
        ]),
      ),
    );
    if (v != null) KidsStore.I.setReciter(v);
  }

  Future<String?> _pad(String title) => showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _CodePad(title: title),
      );

  Future<void> _setCode() async {
    final a = await _pad(tr('اختر رمزًا من أربعة أرقام'));
    if (a == null || !mounted) return;
    final b = await _pad(tr('أعد كتابة الرمز'));
    if (b == null || !mounted) return;
    if (a != b) {
      toast(context, tr('لم يتطابق الرمزان'));
      return;
    }
    final acc = Cloud.I.signedIn ? Cloud.I.email.toLowerCase() : '';
    KidsStore.I.setCode(a, account: acc);
    toast(context, acc.isEmpty ? tr('وُضع الرمز. سجّل دخولك لتستطيع استعادته إن نسيته') : tr('وُضع الرمز، ويُستعاد بحسابك إن نسيته'));
  }

  @override
  Widget build(BuildContext context) {
    final b = brownOf(context);
    return ListenableBuilder(
      listenable: KidsStore.I,
      builder: (context, _) {
        final st = KidsStore.I;
        final now = DateTime.now();
        final week = [for (var k = 6; k >= 0; k--) now.subtract(Duration(days: k))];
        final secs = [for (final d in week) st.days[KidsStore.dayKey(d)]?[0] ?? 0];
        final most = secs.fold<int>(60, math.max);
        final stages = [for (final d in week) st.days[KidsStore.dayKey(d)]?[1] ?? 0].fold<int>(0, (a, c) => a + c);
        // the days by their first letters, as calendars write them (Monday first)
        const names = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
        Widget row(IconData icon, String title, String note, {Widget? trailing, VoidCallback? onTap}) => ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              leading: IconSquare(icon, b),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              subtitle: Text(note, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              trailing: trailing ?? (onTap == null ? null : const FwdIcon()),
              onTap: onTap,
            );
        barAwayWhen(this.context, st.locked);
        return Scaffold(
          appBar: GlassAppBar(title: Text(tr('وليّ الأمر'))),
          body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
            Row(children: [
              _Count(Sf.flag_rounded, _kTones[1], ar(st.done), tr('مرحلة أتمّها')),
              const SizedBox(width: 8),
              _Count(Sf.star_rounded, const Color(0xFFE0A21F), ar(st.starsAll), tr('نجمة')),
              const SizedBox(width: 8),
              _Count(Sf.local_fire_department_rounded, const Color(0xFFFF9500), ar(st.streak), tr('يوم متتالٍ')),
            ]),
            const SizedBox(height: 12),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('آخر سبعة أيام'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                Text('${ar(secs.fold<int>(0, (a, c) => a + c) ~/ 60)} ${tr('دقيقة')} • ${ar(stages)} ${tr('مرحلة')}', style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.8)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 118,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (var k = 0; k < 7; k++)
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          Text(secs[k] == 0 ? '' : ar((secs[k] / 60).ceil()), style: TextStyle(fontSize: 11, color: softInk(context))),
                          const SizedBox(height: 3),
                          Container(
                            width: 18,
                            height: 4 + 66 * secs[k] / most,
                            decoration: BoxDecoration(color: secs[k] == 0 ? b.withValues(alpha: 0.14) : _kTones[k], borderRadius: BorderRadius.circular(6)),
                          ),
                          const SizedBox(height: 6),
                          Text(names[week[k].weekday - 1], style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: softInk(context))),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('قوّة الطريق'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const _Levels(),
              ]),
            ),
            if (st.miss.isNotEmpty) ...[
              const SizedBox(height: 12),
              SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('ما يحتاج إلى مراجعة'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  Text(tr('ما أخطأ فيه يعود إليه بعد يوم، ثم يومين، ثم أربعة، حتى يثبت'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final k in st.miss.keys.take(24))
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                        decoration: BoxDecoration(color: _toneFace(context, _kTones[3]), borderRadius: BorderRadius.circular(14)),
                        child: _Glyph(KidItem(k).show, size: 22, color: _ink(context)),
                      ),
                  ]),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                row(Sf.record_voice_over_rounded, tr('قارئ الآيات'), tr([for (final r in kKidReciters) if (r.$1 == st.reciter) r.$2].first), onTap: _pickReciter),
                const Divider(height: 1, indent: 66),
                row(Sf.download_for_offline_rounded, tr('حمّل الأصوات كلها'), tr('لئلا تنقطع إذا انقطع الإنترنت'), onTap: () => showKidsDownload(context)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Text(tr('صوت المعلّم مصنوع بالذكاء الاصطناعي، والآيات بصوت القارئ دائمًا.'), style: TextStyle(fontSize: 12, height: 1.7, color: softInk(context))),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                row(Sf.lock_rounded, tr(st.code.isEmpty ? 'ضع رمز وليّ الأمر' : 'غيّر الرمز'), tr(st.code.isEmpty ? 'أربعة أرقام لا يعرفها الطفل' : (st.owner.isEmpty ? 'لم يُربط حساب لاستعادته' : 'يُستعاد بحسابك إن نسيته')), onTap: _setCode),
                const Divider(height: 1, indent: 66),
                row(
                  Sf.menu_book_rounded,
                  tr('اقفل التطبيق على وضع الأطفال'),
                  tr('لا يخرج الطفل إلى بقية التطبيق إلا بالرمز، ويفتح التطبيق على الطريق مباشرة'),
                  trailing: Switch.adaptive(
                    value: st.locked,
                    activeTrackColor: b,
                    onChanged: (v) {
                      if (v && st.code.isEmpty) {
                        toast(context, tr('ضع الرمز أولًا'));
                        return;
                      }
                      st.setLocked(v);
                    },
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: row(Sf.lock_rounded, tr('امنع الخروج من التطبيق كله'), tr('خطوات قفل الهاتف على هذا التطبيق، حتى لا يخرج الطفل منه'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KidsPinGuide()))),
            ),
          ]),
        );
      },
    );
  }
}

/// The three blocks of the first letters, one on two.
void paintKidBlocks(Canvas c, Size s, bool dark) {
    final u = s.width / 66;
    // the soft shade they throw on the card
    c.drawOval(Rect.fromLTWH(4 * u, 57 * u, 58 * u, 7 * u), Paint()..color = Colors.black.withValues(alpha: dark ? 0.35 : 0.10));
    void block(double x, double y, String letter, Color tone, double lean) {
      const a = 26.0, d = 6.0;
      c.save();
      c.translate((x + a / 2) * u, (y + a / 2) * u);
      c.rotate(lean);
      c.translate(-a / 2 * u, -a / 2 * u);
      final top = Path()
        ..moveTo(2 * u, 0)
        ..lineTo((2 + d) * u, -d * 0.8 * u)
        ..lineTo((a + d - 1) * u, -d * 0.8 * u)
        ..lineTo((a - 1) * u, 0)
        ..close();
      final side = Path()
        ..moveTo((a - 0.6) * u, 1 * u)
        ..lineTo((a + d - 1) * u, -d * 0.8 * u)
        ..lineTo((a + d - 1) * u, (a - d * 0.8 - 2) * u)
        ..lineTo((a - 0.6) * u, (a - 1) * u)
        ..close();
      final join = Paint()
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.6 * u;
      for (final (p, col) in [(top, Color.lerp(tone, Colors.white, 0.42)!), (side, Color.lerp(tone, Colors.black, 0.26)!)]) {
        c.drawPath(p, join..color = col..style = PaintingStyle.fill);
        c.drawPath(p, join..style = PaintingStyle.stroke);
      }
      final face = Rect.fromLTWH(0, 0, a * u, a * u);
      final rr = RRect.fromRectAndRadius(face, Radius.circular(5.5 * u));
      c.drawRRect(rr, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.20)!, tone]).createShader(face));
      // a plate for the letter, set into the face
      c.drawRRect(rr.deflate(3.2 * u), Paint()..color = Colors.white.withValues(alpha: 0.94));
      final tp = TextPainter(text: TextSpan(text: letter, style: TextStyle(fontFamily: quranFont(), fontSize: 17 * u, height: 1.2, fontWeight: FontWeight.w700, color: Color.lerp(tone, Colors.black, 0.28))), textDirection: TextDirection.rtl)..layout();
      tp.paint(c, Offset((a * u - tp.width) / 2, (a * u - tp.height) / 2 - 1.6 * u));
      c.restore();
    }

    block(33, 33, 'أ', const Color(0xFF2F8F7A), 0.02);
    block(3, 33, 'ب', const Color(0xFFE98A2B), -0.03);
    block(17, 6.5, 'ت', const Color(0xFF4A7FD6), 0.07);
}

/// How the parent keeps the child inside the app: the phone's own lock on one app, step by step.
class KidsPinGuide extends StatelessWidget {
  const KidsPinGuide({super.key});
  @override
  Widget build(BuildContext context) {
    final b = brownOf(context);
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final steps = ios
        ? const [
            ('افتح «الإعدادات» في الآيفون', 'التطبيق الرمادي الذي عليه ترس.'),
            ('ادخل «تسهيلات الاستخدام»', 'انزل قليلًا في صفحة الإعدادات لتجدها.'),
            ('ادخل «الوصول الموجَّه»', 'تجدها في آخر الصفحة، في قسم «عام».'),
            ('شغّل «الوصول الموجَّه»', 'ثم ادخل «إعدادات رمز الدخول» وضع رمزًا لا يعرفه الطفل.'),
            ('ارجع إلى هذا التطبيق وافتح وضع الأطفال', 'والطفل على الطريق أو في درس.'),
            ('اضغط الزر الجانبي ثلاث مرات بسرعة', 'ثم اضغط «بدء» في أعلى الشاشة. الآن لا يخرج الطفل من التطبيق.'),
            ('للخروج', 'اضغط الزر الجانبي ثلاث مرات، واكتب الرمز، ثم اضغط «إنهاء».'),
          ]
        : const [
            ('افتح «الإعدادات» في الهاتف', 'ثم ادخل «الأمان والخصوصية».'),
            ('ادخل «إعدادات الأمان الأخرى»', 'ثم «تثبيت التطبيق» وشغّله، واطلب رمز القفل عند الإلغاء.'),
            ('ارجع إلى هذا التطبيق وافتح وضع الأطفال', 'والطفل على الطريق أو في درس.'),
            ('افتح التطبيقات الأخيرة', 'اضغط أيقونة التطبيق في أعلى بطاقته، ثم «تثبيت هذا التطبيق».'),
            ('للخروج', 'اضغط زرّي الرجوع والتطبيقات الأخيرة معًا لحظة، ثم اكتب رمز القفل.'),
          ];
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('منع الخروج من التطبيق'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 12),
          child: Text(
            tr(ios
                ? 'قفل وضع الأطفال يمنع الخروج إلى بقية التطبيق. ولمنع الخروج من التطبيق كله، في الآيفون خاصية اسمها «الوصول الموجَّه»، تشغّلها مرة واحدة ثم تبدؤها متى شئت.'
                : 'قفل وضع الأطفال يمنع الخروج إلى بقية التطبيق. ولمنع الخروج من التطبيق كله، في الهاتف خاصية اسمها «تثبيت التطبيق».'),
            style: TextStyle(fontSize: 14, height: 1.9, color: softInk(context)),
          ),
        ),
        SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            for (var k = 0; k < steps.length; k++) ...[
              if (k > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: b.withValues(alpha: isDark(context) ? 0.28 : 0.13), shape: BoxShape.circle),
                    child: Text(ar(k + 1), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: b)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(steps[k].$1), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.6)),
                      Text(tr(steps[k].$2), style: TextStyle(fontSize: 13, height: 1.8, color: softInk(context))),
                    ]),
                  ),
                ]),
              ),
            ],
          ]),
        ),
        if (ios) ...[
          const SizedBox(height: 14),
          SoftButton(
            label: tr('افتح الإعدادات'),
            icon: Sf.settings_rounded,
            soft: true,
            onTap: () async {
              try {
                await launchUrl(Uri.parse('app-settings:'));
              } catch (_) {}
            },
          ),
        ],
      ]),
    );
  }
}
