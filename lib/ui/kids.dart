import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/quran.dart';
import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/kids.dart';
import '../services/tr.dart';
import '../services/tts.dart';
import 'browse_kit.dart';
import 'common.dart';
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

/// The door on «تصفح». Nothing at all where the mode is not offered.
class KidsDoor extends StatelessWidget {
  const KidsDoor({super.key});
  @override
  Widget build(BuildContext context) {
    if (!kKidsOn) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: ListenableBuilder(
        listenable: KidsStore.I,
        builder: (context, _) {
          final st = KidsStore.I;
          const tone = Color(0xFF2F7D6B);
          return SoftCard(
            radius: 26,
            tint: tone,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            onTap: () => openKids(context),
            child: Row(children: [
              const _KidsMark(tone, size: 58),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('وضع الأطفال'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.45)),
                  Text(
                    st.done == 0 ? tr('من الحروف إلى حفظ قصار السور، مرحلة مرحلة') : '${tr('المرحلة')} ${ar(st.current + 1)} • ${ar(st.starsAll)} ${tr('نجمة')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5),
                  ),
                ]),
              ),
              FwdIcon(size: 17, color: softInk(context)),
            ]),
          );
        },
      ),
    );
  }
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
    (Sf.menu_book_rounded, Color(0xFF2F7D6B), 'طريق يتعلّم فيه طفلك القرآن', 'يبدأ بالحروف وأصواتها، ثم الحركات والمد والشدة، ثم يحفظ قصار السور آية آية. وينفع الكبير الذي يريد أن يبدأ من الأول.'),
    (Sf.flag_rounded, Color(0xFF8A5E24), 'مرحلة تفتح التي بعدها', 'المراحل كلها أمامه على الطريق، ولا يُفتح منها إلا التي وصل إليها. في كل مرحلة يسمع، ويختار، وينطق، ثم ينال نجومه. وبعد كل سبع مراحل سورة قصيرة وهدية.'),
    (Sf.lock_rounded, Color(0xFF6B4FA0), 'رمز لوليّ الأمر', 'من زر «وليّ الأمر» في أعلى الطريق تضع رمزًا من أربعة أرقام، وترى ما أنجزه طفلك كل يوم. وإذا قفلتَ الوضع لم يخرج الطفل منه إلى بقية التطبيق إلا برمزك.'),
    (Sf.person_rounded, Color(0xFFA8433A), 'إذا نسيت الرمز', 'سجّل دخولك بحسابك قبل وضع الرمز؛ فإذا نسيته أعدتَ ضبطه بالحساب نفسه. ولمنع الخروج من التطبيق كله استعمل «الوصول الموجَّه» من إعدادات الآيفون.'),
  ];

  void _next() {
    if (_i < _pages.length - 1) {
      _pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else {
      KidsStore.I.setIntroSeen();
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
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p.$2.withValues(alpha: isDark(context) ? 0.20 : 0.11)),
                      child: Orb(p.$1, p.$2, size: 104),
                    ),
                    const SizedBox(height: 30),
                    Text(tr(p.$3), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.5)),
                    const SizedBox(height: 14),
                    Text(tr(p.$4), textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.9, color: softInk(context))),
                  ]),
                );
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
            child: _KidButton(label: tr(_i < _pages.length - 1 ? 'التالي' : 'ابدأ'), tone: _pages[_i].$2, onTap: _next),
          ),
        ]),
      ),
    );
  }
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
    _sc = ScrollController(initialScrollOffset: math.max(0, KidsStore.I.current * _row - 150));
  }

  @override
  void dispose() {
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
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KidsParent()));
  }

  Future<void> _open(int i) async {
    final st = KidsStore.I;
    if (!st.open(i)) {
      toast(context, tr('أكمل المرحلة التي قبلها لتفتح هذه'));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => KidsLesson(index: i)));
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
        // locked on the children's road: the bar of the app is not there to leave by
        barAwayWhen(this.context, st.locked);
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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Row(children: [
                  _Count(Sf.flag_rounded, _kTones[1], '${ar(st.done)} ${tr('من')} ${ar(road.length)}', tr('مرحلة')),
                  const SizedBox(width: 8),
                  _Count(Sf.star_rounded, const Color(0xFFE0A21F), ar(st.starsAll), tr('نجمة')),
                  const SizedBox(width: 8),
                  _Count(Sf.celebration_rounded, _kTones[3], ar(st.gifts), tr('هدية')),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: _TreeCard(done: st.done, gifts: st.gifts, tone: here),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final w = box.maxWidth;
                  return ListView.builder(
                    controller: _sc,
                    padding: EdgeInsets.only(top: 14, bottom: barRoom(context) + 40),
                    itemExtent: _row,
                    itemCount: road.length,
                    itemBuilder: (context, i) {
                      final s = road[i];
                      final x = _x(i, w);
                      final state = st.stars.containsKey(i) ? 2 : (i == cur ? 1 : 0);
                      final tone = kidTone(i);
                      final node = _Node(stage: s, state: state, stars: st.stars[i] ?? 0, tone: tone, onTap: () => _open(i));
                      final left = x < w / 2;
                      return Stack(clipBehavior: Clip.none, children: [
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
                            child: _GroupTag(s.group!, dim: i > cur, tone: tone),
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
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: b)),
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

/// A stage on the road: 0 not reached, 1 the one to do now, 2 done.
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
      0 => [_toneFace(context, tone), _toneFace(context, tone, 1.6)],
      _ => [Color.lerp(tone, Colors.white, state == 1 ? 0.26 : 0.16)!, tone],
    };
    final ink = state == 0 ? _toneInk(context, tone).withValues(alpha: 0.85) : Colors.white;
    final ayah = stage.kind == KidKind.ayah;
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
                border: Border.all(color: state == 0 ? tone.withValues(alpha: 0.30) : Colors.white.withValues(alpha: isDark(context) ? 0.55 : 0.95), width: state == 1 ? 3.5 : 2.5),
                boxShadow: [
                  if (state == 1) BoxShadow(color: tone.withValues(alpha: 0.24), spreadRadius: 7),
                  if (state != 0) BoxShadow(color: _lip(tone), offset: const Offset(0, 4)),
                ],
              ),
              child: ayah
                  ? Text(stage.mark, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink))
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

// ───────────────────────────── the lesson

/// One step of a lesson.
class _Step {
  /// learn | pick | word | say | listen | order
  final String kind;
  final String prompt;

  /// What is shown large, what is spoken by the teaching voice, and the right answer.
  final List<String> show;
  final String speak, answer;
  final List<String> choices;

  /// The words shown large, or the choices, are plain words of the app (a rule's name), not Quran.
  final bool plainShow, plainChoices;

  /// A rule's own words, under its name.
  final String note;
  const _Step(this.kind, this.prompt,
      {this.show = const [], this.speak = '', this.answer = '', this.choices = const [], this.plainShow = false, this.plainChoices = false, this.note = ''});
}

final RegExp _tashkeel = RegExp('[\u064B-\u0652\u0670\u0640\u06D6-\u06ED\u08F0-\u08F2]');
String _bare(String s) => s.replaceAll(_tashkeel, '').replaceAll(RegExp('[أإآٱ]'), 'ا');

class KidsLesson extends StatefulWidget {
  final int index;

  /// For the picture tests: the lesson opens at this step.
  final int debugStep;
  const KidsLesson({super.key, required this.index, this.debugStep = 0});
  @override
  State<KidsLesson> createState() => _KidsLessonState();
}

class _KidsLessonState extends State<KidsLesson> {
  late final KidStage stage = KidsStore.I.road[widget.index];
  late final Color tone = kidTone(widget.index);

  /// The colour of the k-th choice: four choices, four colours, the stage's own first.
  Color _hue(int k) => _kTones[(kidToneIndex(widget.index) + k * 2) % _kTones.length];
  late final math.Random _rnd = math.Random(widget.index * 7919 + 13);
  late final List<_Step> steps = _build();
  int _i = 0, _mistakes = 0;
  bool _finished = false;
  final _watch = Stopwatch()..start();

  // the step in hand
  String? _picked;
  bool _right = false;
  int _heard = 0;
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
    AudioCtl.I.addListener(_onAudio);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    barAwayWhen(context, KidsStore.I.locked);
  }

  @override
  void dispose() {
    KidsStore.I.spent(_watch.elapsed.inSeconds);
    AudioCtl.I.removeListener(_onAudio);
    _hearEnd?.cancel();
    Tts.I.stop();
    if (_listening) _stt.stop();
    if (stage.kind == KidKind.ayah) AudioCtl.I.stop();
    super.dispose();
  }

  List<_Step> _build() {
    final out = <_Step>[];
    if (stage.kind == KidKind.ayah) {
      final words = QuranData.I.ayahs[stage.g].text.split(' ').where((w) => _bare(w).contains(RegExp('[\u0621-\u064A]'))).toList();
      out.add(_Step('listen', 'استمع إلى الآية ثلاث مرات وردّد معها', show: words));
      if (words.length >= 3) {
        final part = words.take(8).toList();
        out.add(_Step('order', words.length > 8 ? 'رتّب أول الآية كما سمعتها' : 'رتّب كلمات الآية كما سمعتها', show: part));
      }
      // then from memory: the phone listens, and counts the words it heard of the ayah
      out.add(_Step('recite', 'اقرأ الآية من حفظك', show: words, choices: QuranData.I.cleanWords(stage.g)));
      return out;
    }
    if (stage.kind == KidKind.rule) {
      final r = kKidRules[stage.rule];
      final rest = [for (var k = 0; k < kKidRules.length; k++) if (k != stage.rule) kKidRules[k]]..shuffle(_rnd);
      out.add(_Step('rule', r.title, show: r.examples, note: r.note, speak: '${r.title}. ${r.note}'));
      final ex = r.examples[_rnd.nextInt(r.examples.length)];
      out.add(_Step('word', 'أيّ مثال فيه ${r.title}؟', show: [r.title], plainShow: true, answer: ex, choices: ([ex, rest[0].examples.first, rest[1].examples.first]..shuffle(_rnd))));
      final ex2 = r.examples[(r.examples.indexOf(ex) + 1) % r.examples.length];
      out.add(_Step('word', 'ما حكم التجويد في هذا المثال؟', show: [ex2], answer: r.title, plainChoices: true, choices: ([r.title, rest[2].title, rest[3].title]..shuffle(_rnd))));
      return out;
    }
    if (stage.kind == KidKind.pair || stage.kind == KidKind.word) {
      final pair = stage.kind == KidKind.pair;
      final all = [for (var k = 0; k < kKidWords.length; k++) pair ? kidPair(k) : kKidWords[k]];
      final it = all[stage.word], ps = kidPieces(it);
      final wrong = [for (final x in all) if (x != it) x]..shuffle(_rnd);
      out.add(_Step('learn', pair ? 'حرفان نقرؤهما معًا' : 'ثلاثة حروف صارت كلمة', show: [...ps, it], speak: it));
      out.add(_Step('pick', 'اسمع ثم اختر ما سمعت', speak: it, answer: it, choices: ([it, ...wrong.take(pair ? 3 : 2)]..shuffle(_rnd))));
      out.add(_Step('order', pair ? 'اسمع ثم رتّب الحرفين' : 'اسمع الكلمة ثم ركّبها من حروفها', show: ps, speak: it));
      out.add(_Step('say', pair ? 'اقرأ الحرفين معًا' : 'اقرأ الكلمة', show: [it], speak: it, answer: _bare(it)));
      return out;
    }
    final l = kKidLetters[stage.letter];
    List<String> others(int n) {
      final pool = [for (var k = 0; k < 28; k++) if (k != stage.letter) k]..shuffle(_rnd);
      // letters that look alike come first: they are the ones a child mixes up
      pool.sort((a, b) => (a - stage.letter).abs().compareTo((b - stage.letter).abs()));
      final near = pool.take(4).toList()..shuffle(_rnd);
      return [for (final k in near.take(n)) kKidLetters[k].ch];
    }

    if (stage.kind == KidKind.letter) {
      final forms = l.joins ? [l.ch, '${l.ch}ـ', 'ـ${l.ch}ـ', 'ـ${l.ch}'] : [l.ch, 'ـ${l.ch}'];
      out.add(_Step('learn', 'هذا حرف ${l.name}', show: forms, speak: l.name));
      out.add(_Step('pick', 'أين حرف ${l.name}؟', speak: l.name, answer: l.ch, choices: ([l.ch, ...others(3)]..shuffle(_rnd))));
      final w = _wordWith(l.ch);
      if (w != null) out.add(_Step('word', 'أيّ كلمة فيها حرف ${l.name}؟', show: [l.ch], answer: w.$1, choices: ([w.$1, ...w.$2]..shuffle(_rnd))));
      out.add(_Step('say', 'قل: ${l.name}', show: [l.ch], speak: l.name, answer: _bare(l.name)));
      return out;
    }
    final snd = kKidSounds[stage.sound];
    final forms = snd.forms(l.ch);
    out.add(_Step('learn', '${snd.title}: ${snd.note}', show: forms, speak: forms.join('، ')));
    for (final f in forms) {
      final same = [for (final s in kKidSounds.take(3)) s.forms(l.ch).first].where((x) => x != f);
      final far = [for (final o in others(3)) snd.forms(o)[forms.indexOf(f)]];
      final ch = <String>{f, ...same.take(forms.length == 1 ? 2 : 1), ...far}.take(4).toList()..shuffle(_rnd);
      out.add(_Step('pick', 'اسمع ثم اختر ما سمعت', speak: f, answer: f, choices: ch));
    }
    out.add(_Step('say', 'انطق كما سمعت', show: forms, speak: forms.join('، '), answer: _bare(forms.first)));
    return out;
  }

  /// A word of the short surahs that holds the letter, and two that do not.
  (String, List<String>)? _wordWith(String ch) {
    final q = QuranData.I;
    final from = q.surahStart[93], to = q.ayahs.length;
    String? has;
    final not = <String>[];
    for (var k = 0; k < 400 && (has == null || not.length < 2); k++) {
      final g = from + _rnd.nextInt(to - from);
      for (final w in q.ayahs[g].text.split(' ')) {
        final b = _bare(w);
        if (b.length < 3 || b.length > 7 || !b.contains(RegExp('^[\u0621-\u064A]+\$'))) continue;
        if (b.contains(ch)) {
          has ??= w;
        } else if (not.length < 2 && !not.contains(w)) {
          not.add(w);
        }
      }
    }
    return has == null || not.length < 2 ? null : (has, not);
  }

  _Step get step => steps[_i];

  void _enter() {
    if (!mounted) return;
    _picked = null;
    _chosen = null;
    _right = false;
    _heard = 0;
    _said = '';
    _tries = 0;
    _placed.clear();
    final s = step;
    if (s.kind == 'order') _order = [for (var k = 0; k < s.show.length; k++) k]..shuffle(_rnd);
    setState(() {});
    if (s.kind == 'learn' || s.kind == 'pick' || s.kind == 'rule' || (s.kind == 'order' && s.speak.isNotEmpty)) _speak();
  }

  Future<void> _speak() async {
    // the picture tests have no phone under them to sound anything
    if (KidsStore.debugOn) return;
    final s = step;
    if (s.kind == 'listen') {
      // a hearing counts when the ayah has been heard to its end, not when the button is pressed
      if (_hearing) return;
      _hearing = true;
      _wasPlaying = false;
      _hearEnd?.cancel();
      _hearEnd = Timer(Duration(seconds: 6 + s.show.length), _heardOnce);
      await AudioCtl.I.playRange(stage.g, stage.g, forceAyah: true);
      return;
    }
    if (s.speak.isEmpty) return;
    // the teaching voice: a person's recording where there is one (a letter with its fatha, damma or
    // kasra), and the phone's own voice for what has not been recorded yet
    for (final part in s.speak.split('، ')) {
      if (!mounted || step != s) return;
      await _sound(part, () => mounted && step == s);
    }
  }

  /// One piece sounded: a recording where there is one; letters put together are first read one by one in
  /// the recorded voice, then a whole word is said by the phone's voice until words are recorded too.
  Future<void> _sound(String part, bool Function() still) async {
    final c = _clipOf(part);
    if (c != null && await AudioCtl.I.clip(c)) return;
    if (stage.kind == KidKind.pair || stage.kind == KidKind.word) {
      final ps = kidPieces(part);
      var said = ps.length > 1;
      for (final x in ps) {
        if (!still()) return;
        final k = _clipOf(x);
        if (k == null || !await AudioCtl.I.clip(k)) said = false;
      }
      if (said && ps.length < 3) return;
    }
    if (still()) await Tts.I.speak(part);
  }

  /// One piece alone (a letter with its sound), said when it is touched.
  Future<void> _sayOne(String part) async {
    if (KidsStore.debugOn) return;
    HapticFeedback.selectionClick();
    await _sound(part, () => mounted);
  }

  static String? _clipOf(String form) {
    final m = RegExp('^(.)([\u064E\u064F\u0650])\$').firstMatch(form);
    if (m == null) return null;
    final ch = m.group(1) == 'أ' ? 'ا' : m.group(1)!;
    final i = kKidLetters.indexWhere((l) => l.ch == ch);
    if (i < 0) return null;
    final h = const {'\u064E': 'f', '\u064F': 'd', '\u0650': 'k'}[m.group(2)];
    return 'assets/kids/${(i + 1).toString().padLeft(2, '0')}_$h.mp3';
  }

  bool _hearing = false, _wasPlaying = false;
  Timer? _hearEnd;

  void _heardOnce() {
    if (!_hearing || !mounted) return;
    _hearing = false;
    _hearEnd?.cancel();
    setState(() => _heard++);
  }

  void _onAudio() {
    if (!_hearing) return;
    if (AudioCtl.I.playing) {
      _wasPlaying = true;
    } else if (_wasPlaying) {
      _heardOnce();
    }
  }

  void _next() {
    Tts.I.stop();
    _hearing = false;
    _hearEnd?.cancel();
    if (_i + 1 < steps.length) {
      _i++;
      _enter();
      return;
    }
    final got = _mistakes == 0 ? 3 : (_mistakes <= 2 ? 2 : 1);
    KidsStore.I.finish(widget.index, got);
    HapticFeedback.mediumImpact();
    setState(() => _finished = true);
  }

  /// The choice under the finger, not yet confirmed.
  String? _chosen;

  /// A choice is touched: it is marked and said, and counts only when the child confirms it.
  void _choose(String c) {
    if (_right) return;
    setState(() {
      _chosen = c;
      _picked = null;
    });
    HapticFeedback.selectionClick();
    if (!step.plainChoices) _sayOne(c);
  }

  void _pick(String c) {
    if (_right) return;
    final ok = c == step.answer;
    setState(() {
      _picked = c;
      _chosen = null;
      _right = ok;
    });
    if (ok) {
      HapticFeedback.lightImpact();
      Timer(const Duration(milliseconds: 750), () {
        if (mounted) _next();
      });
    } else {
      _mistakes++;
      HapticFeedback.heavyImpact();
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
        Timer(const Duration(milliseconds: 800), () {
          if (mounted) _next();
        });
      }
    } else {
      _mistakes++;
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
    await Tts.I.stop();
    try {
      _sttReady = _sttReady ||
          await _stt.initialize(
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
    await _stt.listen(
      onResult: (r) {
        if (!mounted) return;
        final heard = _bare(r.recognizedWords);
        setState(() => _said = r.recognizedWords);
        final want = step.answer;
        var hit = false;
        if (step.kind == 'recite') {
          // the words of the ayah heard in their order: seven of every ten are enough for a child
          final said = normalizeAr(r.recognizedWords).split(' ').where((w) => w.isNotEmpty).toList();
          var k = 0, got = 0;
          for (final w in step.choices) {
            final at = said.indexOf(w, k);
            if (at >= 0) {
              got++;
              k = at + 1;
            }
          }
          hit = step.choices.isNotEmpty && got >= (step.choices.length * 0.7).ceil();
        } else {
          hit = heard.replaceAll(' ', '').contains(want) || (want.isNotEmpty && heard.split(' ').any((w) => w.isNotEmpty && w[0] == want[0] && (w.length - want.length).abs() <= 1));
        }
        if (hit && !_right) {
          setState(() => _right = true);
          _stt.stop();
          HapticFeedback.lightImpact();
          Timer(const Duration(milliseconds: 800), () {
            if (mounted) _next();
          });
        } else if (r.finalResult && !_right) {
          setState(() => _tries++);
        }
      },
      localeId: 'ar_SA',
      listenFor: Duration(seconds: step.kind == 'recite' ? 8 + step.choices.length * 2 : 6),
      pauseFor: Duration(seconds: step.kind == 'recite' ? 4 : 3),
    );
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
        child: _finished
            ? _Done(stage: stage, tone: tone, stars: KidsStore.I.stars[widget.index] ?? 1, hasNext: widget.index + 1 < KidsStore.I.road.length, onNext: () {
                Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => KidsLesson(index: widget.index + 1)));
              })
            : Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Row(children: [
                    for (var k = 0; k < steps.length; k++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(color: k < _i ? tone : tone.withValues(alpha: k == _i ? 0.50 : 0.16), borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 4),
                  child: Text(tr(step.prompt), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.6)),
                ),
                Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 240), child: KeyedSubtree(key: ValueKey(_i), child: _body(context)))),
              ]),
        ),
      ),
    );
  }

  Widget _speaker({double size = 64}) => Pulse(
        low: 0.92,
        child: GestureDetector(onTap: _speak, child: _KidRound(Sf.volume_up_rounded, tone, size: size)),
      );

  /// The microphone: the stage's colour while it waits, red while it listens, green when it heard right.
  Widget _mic() => Pulse(
        low: 0.92,
        child: GestureDetector(
          onTap: _listen,
          child: _KidRound(_right ? Sf.check_rounded : Sf.mic_rounded, _right ? _kGreen : (_listening ? _kRed : tone), size: _listening ? 132 : 120, glow: _listening),
        ),
      );

  Widget _body(BuildContext context) {
    final s = step;
    final b = _toneInk(context, tone);
    switch (s.kind) {
      case 'learn':
        final letter = stage.kind == KidKind.letter;
        return Column(children: [
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: SoftCard(
            radius: 34,
            tint: tone,
            padding: const EdgeInsets.fromLTRB(26, 10, 26, 26),
            // a touch on the letter, or on one of its sounds, says that one alone
            child: letter
                ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: _speak, child: Text(s.show.first, style: _quran(150, color: _ink(context), height: 1.35)))
                : FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                    for (final f in s.show)
                      Pulse(
                        low: 0.94,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _sayOne(f),
                          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(f, style: _quran(s.show.length == 1 ? 130 : 76, color: _ink(context), height: 1.5))),
                        ),
                      ),
                  ])),
            ),
          ),
          const SizedBox(height: 18),
          if (letter && s.show.length > 1)
            Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.rtl, children: [
              for (var k = 1; k < s.show.length; k++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: 74,
                  padding: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: _toneFace(context, _hue(k)), borderRadius: BorderRadius.circular(18), border: Border.all(color: _hue(k).withValues(alpha: 0.32))),
                  child: Column(children: [
                    Text(s.show[k], style: _quran(36, color: _ink(context), height: 1.5)),
                    Text(tr(s.show.length == 2 ? 'في الآخر' : const ['', 'في الأول', 'في الوسط', 'في الآخر'][k]), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _toneInk(context, _hue(k)))),
                  ]),
                ),
            ]),
          const Spacer(),
          _speaker(size: 72),
          const SizedBox(height: 8),
          Text(tr('اضغط لتسمع'), style: TextStyle(fontSize: 13, color: softInk(context))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
            child: _KidButton(label: tr('التالي'), tone: tone, onTap: _next),
          ),
        ]);
      case 'rule':
        return Column(children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Column(children: [
                SoftCard(
                  radius: 26,
                  tint: tone,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Text(tr(s.note), textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 2.0, color: _ink(context), fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 16),
                Text(tr('أمثلة من القرآن'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: b)),
                const SizedBox(height: 8),
                for (final (k, e) in s.show.indexed)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.only(bottom: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _toneFace(context, _hue(k + 1)), borderRadius: BorderRadius.circular(22), border: Border.all(color: _hue(k + 1).withValues(alpha: 0.32))),
                    child: Text(e, textDirection: TextDirection.rtl, style: _quran(36, color: _ink(context), height: 1.9)),
                  ),
              ]),
            ),
          ),
          _speaker(size: 56),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
            child: _KidButton(label: tr('التالي'), tone: tone, onTap: _next),
          ),
        ]);
      case 'recite':
        return Column(children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                // the ayah stays covered while he reads from memory, and shows when he has read it
                child: _right || _tries > 1
                    ? Text(s.show.join(' '), textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(s.show.length > 14 ? 28 : 34, color: _ink(context), height: 2.1))
                    : Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                        Text(s.show.first, style: _quran(40, color: softInk(context), height: 2.0)),
                        Text('  ...', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: softInk(context))),
                      ]),
              ),
            ),
          ),
          _mic(),
          const SizedBox(height: 10),
          SizedBox(
            height: 26,
            child: Text(
              _right ? tr('أحسنت') : (_listening ? tr('أسمعك…') : (_tries > 0 ? tr('لم أسمعها كاملة، حاول مرة أخرى') : tr('اضغط ثم اقرأ'))),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _right ? _kGreen : softInk(context)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            child: Opacity(
              opacity: _tries > 0 && !_right ? 1 : 0,
              child: IgnorePointer(ignoring: !(_tries > 0 && !_right), child: SoftButton(label: tr('قرأتُها'), soft: true, onTap: _next)),
            ),
          ),
        ]);
      case 'pick':
      case 'word':
        final word = s.kind == 'word';
        return Column(children: [
          const SizedBox(height: 10),
          if (!word)
            _speaker()
          else if (s.plainShow)
            Padding(padding: const EdgeInsets.only(top: 10), child: Text(tr(s.show.first), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: b)))
          else
            Text(s.show.first, textDirection: TextDirection.rtl, style: _quran(s.show.first.length > 6 ? 44 : 64, color: b, height: 1.6)),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, textDirection: TextDirection.rtl, children: [
              for (final (k, c) in s.choices.indexed)
                Pulse(
                  low: 0.94,
                  child: GestureDetector(
                    onTap: () => _choose(c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: word ? double.infinity : 150,
                      height: word ? 86 : 132,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.only(bottom: 10),
                      // every choice has a colour of its own, and stands up from the page like a key
                      decoration: BoxDecoration(
                        color: _toneFace(context, _picked == c ? (c == s.answer ? _kGreen : _kRed) : _hue(k), _picked == c || _chosen == c ? 1.9 : 1),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: _picked == c ? (c == s.answer ? _kGreen : _kRed) : _hue(k).withValues(alpha: _chosen == c ? 1 : 0.45), width: _picked == c || _chosen == c ? 3 : 1.5),
                        boxShadow: [BoxShadow(color: (_picked == c ? (c == s.answer ? _kGreen : _kRed) : _hue(k)).withValues(alpha: isDark(context) ? 0.55 : 0.45), offset: const Offset(0, 5))],
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: s.plainChoices
                            ? Padding(padding: const EdgeInsets.only(top: 10), child: Text(tr(c), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink(context))))
                            : Text(c, textDirection: TextDirection.rtl, style: _quran(word ? 40 : 64, color: _ink(context), height: 1.5)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const Spacer(),
          SizedBox(
            height: 40,
            child: _picked == null
                ? null
                : Text(tr(_right ? 'أحسنت' : 'حاول مرة أخرى'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _right ? _kGreen : _kRed)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 14),
            child: Opacity(opacity: _chosen != null ? 1 : 0.4, child: _KidButton(label: tr('تأكيد'), tone: tone, onTap: _chosen != null ? () => _pick(_chosen!) : null)),
          ),
        ]);
      case 'say':
        return Column(children: [
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.rtl, children: [
            for (final f in s.show) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(f, style: _quran(s.show.length == 1 ? 120 : 64, color: _ink(context), height: 1.5))),
          ]),
          const SizedBox(height: 6),
          _speaker(size: 52),
          const Spacer(),
          _mic(),
          const SizedBox(height: 10),
          SizedBox(
            height: 26,
            child: Text(
              _right ? tr('أحسنت') : (_listening ? tr('أسمعك…') : (_tries > 0 ? tr('لم أسمعها جيدًا، حاول مرة أخرى') : tr('اضغط ثم انطق'))),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _right ? _kGreen : softInk(context)),
            ),
          ),
          SizedBox(height: 22, child: _said.isEmpty ? null : Text(_said, style: TextStyle(fontSize: 13, color: softInk(context)))),
          // the phone does not always hear a single sound: after a try the child may go on by himself
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 18),
            child: Opacity(
              opacity: _tries > 0 && !_right ? 1 : 0,
              child: IgnorePointer(ignoring: !(_tries > 0 && !_right), child: SoftButton(label: tr('نطقتُها'), soft: true, onTap: _next)),
            ),
          ),
        ]);
      case 'listen':
        final enough = _heard >= 3;
        return Column(children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                child: Text(s.show.join(' '), textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: _quran(s.show.length > 14 ? 28 : 36, color: _ink(context), height: 2.1)),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < 3; k++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 5),
                width: 14,
                height: 14,
                decoration: BoxDecoration(shape: BoxShape.circle, color: k < _heard ? tone : tone.withValues(alpha: 0.18)),
              ),
          ]),
          const SizedBox(height: 14),
          Pulse(low: 0.92, child: GestureDetector(onTap: _speak, child: _KidRound(Sf.play_arrow_rounded, tone, size: 76))),
          const SizedBox(height: 8),
          Text(tr(enough ? 'أعد الاستماع متى شئت' : 'اضغط لتسمع الآية'), style: TextStyle(fontSize: 13, color: softInk(context))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 14),
            child: Opacity(opacity: enough ? 1 : 0.4, child: _KidButton(label: tr('التالي'), tone: tone, onTap: enough ? _next : null)),
          ),
        ]);
      default: // order
        return Column(children: [
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 18),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
            constraints: const BoxConstraints(minHeight: 132),
            width: double.infinity,
            decoration: BoxDecoration(
              color: _toneFace(context, _right ? _kGreen : tone, 0.7),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _right ? _kGreen : tone.withValues(alpha: 0.35), width: _right ? 2.5 : 1.5),
            ),
            child: Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 8, children: [
              // the pieces all in place join into the word itself
              if (_right && s.speak.isNotEmpty)
                Text(s.show.join(), style: _quran(56, color: _ink(context), height: 1.5))
              else
                for (final k in _placed) Text(s.show[k], style: _quran(32, color: _ink(context), height: 1.9)),
            ]),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 10, runSpacing: 10, children: [
              for (final k in _order)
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
                            color: _toneFace(context, _picked == '$k' ? _kRed : _hue(k)),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _picked == '$k' ? _kRed : _hue(k).withValues(alpha: 0.45), width: 1.5),
                            boxShadow: [BoxShadow(color: (_picked == '$k' ? _kRed : _hue(k)).withValues(alpha: isDark(context) ? 0.55 : 0.45), offset: const Offset(0, 4))],
                          ),
                          child: Text(s.show[k], style: _quran(28, color: _ink(context), height: 1.9)),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const Spacer(),
          Pulse(low: 0.92, child: GestureDetector(onTap: s.speak.isNotEmpty ? _speak : () => AudioCtl.I.playRange(stage.g, stage.g, forceAyah: true), child: _KidRound(Sf.volume_up_rounded, tone, size: s.speak.isNotEmpty ? 72 : 50))),
          const SizedBox(height: 6),
          Text(tr('اسمعها مرة أخرى'), style: TextStyle(fontSize: 12.5, color: softInk(context))),
          const SizedBox(height: 16),
        ]);
    }
  }
}

class _Done extends StatelessWidget {
  final KidStage stage;
  final int stars;
  final bool hasNext;
  final VoidCallback onNext;
  final Color tone;
  const _Done({required this.stage, required this.tone, required this.stars, required this.hasNext, required this.onNext});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(child: IgnorePointer(child: _Confetti())),
      _page(context),
    ]);
  }

  Widget _page(BuildContext context) {
    return Column(children: [
      const Spacer(),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var k = 0; k < 3; k++)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 380 + k * 160),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Padding(
              padding: EdgeInsets.only(left: 6, right: 6, bottom: k == 1 ? 22 : 0),
              child: Icon(k < stars ? Sf.star_rounded : Sf.star_border_rounded, size: k == 1 ? 88 : 68, color: k < stars ? const Color(0xFFF0B429) : softInk(context).withValues(alpha: 0.4)),
            ),
          ),
      ]),
      const SizedBox(height: 18),
      Text(tr('أحسنت'), style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: _toneInk(context, tone))),
      const SizedBox(height: 6),
      Text(tr('أتممت') + ' ${tr(stage.title)}', style: TextStyle(fontSize: 16, color: softInk(context))),
      if (stage.gift) ...[
        const SizedBox(height: 26),
        const Orb(Sf.celebration_rounded, Color(0xFFE0A21F), size: 70),
        const SizedBox(height: 10),
        Text(tr('هدية جديدة في رصيدك'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      ],
      const Spacer(),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
        child: _KidButton(label: tr(hasNext ? 'المرحلة التالية' : 'تمّ'), tone: tone, onTap: hasNext ? onNext : () => Navigator.pop(context)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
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

/// The mark of the children's mode on its door: three letters on a raised square of its colour.
class _KidsMark extends StatelessWidget {
  final Color tone;
  final double size;
  const _KidsMark(this.tone, {this.size = 58});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        margin: const EdgeInsets.only(bottom: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.30),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.28)!, tone]),
          border: Border.all(color: Colors.white.withValues(alpha: isDark(context) ? 0.35 : 0.9), width: 2),
          boxShadow: [BoxShadow(color: _lip(tone), offset: const Offset(0, 4))],
        ),
        child: Text('أ ب', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: size * 0.40, height: 1.25, color: Colors.white, fontWeight: FontWeight.w700)),
      );
}

/// The child's tree over the road: it grows a little with every stage finished, and bears a fruit for
/// every gift won.
class _TreeCard extends StatelessWidget {
  final int done, gifts;
  final Color tone;
  const _TreeCard({required this.done, required this.gifts, required this.tone});

  static const List<(int, String)> _ages = [(0, 'بذرة'), (1, 'نبتة'), (7, 'شجيرة'), (28, 'شجرة'), (84, 'شجرة مثمرة'), (200, 'شجرة باسقة')];

  @override
  Widget build(BuildContext context) {
    var age = 0;
    for (var k = 0; k < _ages.length; k++) {
      if (done >= _ages[k].$1) age = k;
    }
    final next = age + 1 < _ages.length ? _ages[age + 1] : null;
    final from = _ages[age].$1;
    final part = next == null ? 1.0 : ((done - from) / (next.$1 - from)).clamp(0.0, 1.0);
    final ink = _toneInk(context, tone);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
      decoration: BoxDecoration(
        color: _toneFace(context, tone, 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tone.withValues(alpha: 0.22)),
      ),
      child: Row(children: [
        SizedBox(width: 64, height: 64, child: CustomPaint(painter: _TreePaint(done: done, gifts: gifts, dark: isDark(context)))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Text(tr('شجرتك'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
              const SizedBox(width: 6),
              Text(tr(_ages[age].$2), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: ink)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: part, minHeight: 7, backgroundColor: tone.withValues(alpha: 0.16), valueColor: AlwaysStoppedAnimation<Color>(tone)),
            ),
            const SizedBox(height: 5),
            Text(
              next == null ? tr('بلغت شجرتك تمامها') : '${tr('تكبر بعد')} ${ar(next.$1 - done)} ${tr('مرحلة')} • ${ar(gifts)} ${tr('ثمرة')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: softInk(context), height: 1.4),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// The tree itself: a seed in the ground, then a shoot, then a trunk whose crown fills with leaves as the
/// stages go by, with a fruit for each gift. Rounds and soft lines only.
class _TreePaint extends CustomPainter {
  final int done, gifts;
  final bool dark;
  _TreePaint({required this.done, required this.gifts, required this.dark});
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    const leaf = Color(0xFF3FA66B), leafDeep = Color(0xFF2B8554), bark = Color(0xFF8A5A33), fruit = Color(0xFFE0A21F);
    final ground = Paint()..color = (dark ? const Color(0xFF6B4A2C) : const Color(0xFFC9A77A)).withValues(alpha: 0.85);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.14, h * 0.86, w * 0.72, h * 0.09), Radius.circular(h * 0.05)), ground);
    if (done <= 0) {
      // a seed resting on the ground
      canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.82), width: w * 0.16, height: h * 0.11), Paint()..color = bark);
      return;
    }
    // how tall it stands: quickly at first, then slowly, never quite to the top
    final g = 1 - math.exp(-done / 22);
    final top = h * (0.80 - 0.56 * g);
    final trunk = Paint()
      ..color = bark
      ..strokeWidth = w * (0.05 + 0.07 * g)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(w / 2, h * 0.87), Offset(w / 2, top + h * 0.10), trunk);
    if (done < 7) {
      // a shoot: a stem with a pair of leaves, and one more pair for each stage
      for (var k = 0; k < math.min(done, 3); k++) {
        final y = h * 0.74 - k * h * 0.10;
        for (final side in const [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(w / 2 + side * w * 0.11, y);
          canvas.rotate(side * -0.6);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.22, height: h * 0.11), Paint()..color = k.isEven ? leaf : leafDeep);
          canvas.restore();
        }
      }
      return;
    }
    // the crown: rounds laid in rings, more of them as the tree grows
    final n = (5 + done ~/ 6).clamp(5, 16);
    final cx = w / 2, cy = top + h * 0.06;
    final rad = w * (0.15 + 0.12 * g);
    final spots = <Offset>[Offset(cx, cy)];
    for (var k = 1; k < n; k++) {
      final ring = k <= 6 ? 1 : 2;
      final a = k * 2.399963;
      spots.add(Offset(cx + math.cos(a) * rad * 0.62 * ring, cy + math.sin(a) * rad * 0.46 * ring));
    }
    for (var k = spots.length - 1; k >= 0; k--) {
      canvas.drawCircle(spots[k], rad * (k == 0 ? 0.95 : 0.62), Paint()..color = k.isEven ? leaf : leafDeep);
    }
    final fr = math.min(gifts, 8);
    for (var k = 0; k < fr; k++) {
      final a = 0.9 + k * 2.399963;
      final o = Offset(cx + math.cos(a) * rad * 0.9, cy + math.sin(a) * rad * 0.62);
      canvas.drawCircle(o, w * 0.045, Paint()..color = Colors.white.withValues(alpha: 0.9));
      canvas.drawCircle(o, w * 0.034, Paint()..color = fruit);
    }
  }

  @override
  bool shouldRepaint(covariant _TreePaint old) => old.done != done || old.gifts != gifts || old.dark != dark;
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
