import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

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
              const Orb(Sf.menu_book_rounded, tone, size: 54),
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
                    Orb(p.$1, p.$2, size: 104),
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
                decoration: BoxDecoration(color: k == _i ? brownOf(context) : brownOf(context).withValues(alpha: 0.22), borderRadius: BorderRadius.circular(4)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
            child: SoftButton(label: tr(_i < _pages.length - 1 ? 'التالي' : 'ابدأ'), onTap: _next),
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
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Row(children: [
                  _Count(Sf.flag_rounded, const Color(0xFF8A5E24), '${ar(st.done)} ${tr('من')} ${ar(road.length)}', tr('مرحلة')),
                  const SizedBox(width: 8),
                  _Count(Sf.star_rounded, kGoldDeep, ar(st.starsAll), tr('نجمة')),
                  const SizedBox(width: 8),
                  _Count(Sf.celebration_rounded, const Color(0xFFA8433A), ar(st.gifts), tr('هدية')),
                ]),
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
                      final node = _Node(stage: s, state: state, stars: st.stars[i] ?? 0, onTap: () => _open(i));
                      final left = x < w / 2;
                      return Stack(clipBehavior: Clip.none, children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _Path(
                              from: Offset(x, _row / 2),
                              to: i + 1 < road.length ? Offset(_x(i + 1, w), _row * 1.5) : null,
                              color: (i < cur ? kGold : brownOf(context).withValues(alpha: 0.20)),
                            ),
                          ),
                        ),
                        if (s.group != null)
                          Positioned(
                            top: _row / 2 - 17,
                            left: left ? x + 58 : null,
                            right: left ? null : w - x + 58,
                            child: _GroupTag(s.group!, dim: i > cur),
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(children: [
            Icon(icon, size: 20, color: tone),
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
  const _GroupTag(this.text, {required this.dim});
  @override
  Widget build(BuildContext context) {
    final b = brownOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: b.withValues(alpha: dim ? 0.14 : 0.35)),
      ),
      child: Text(tr(text), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: dim ? softInk(context) : b)),
    );
  }
}

class _Path extends CustomPainter {
  final Offset from;
  final Offset? to;
  final Color color;
  _Path({required this.from, required this.to, required this.color});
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
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_Path o) => o.from != from || o.to != to || o.color != color;
}

/// A stage on the road: 0 not reached, 1 the one to do now, 2 done.
class _Node extends StatelessWidget {
  final KidStage stage;
  final int state, stars;
  final VoidCallback onTap;
  const _Node({required this.stage, required this.state, required this.stars, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final b = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    final size = state == 1 ? 78.0 : 66.0;
    final face = switch (state) {
      2 => const [Color(0xFFE2BE6A), Color(0xFFC9A24A)],
      1 => [Color.lerp(b, Colors.white, 0.18)!, b],
      _ => [cs.surface, cs.surface],
    };
    final ink = state == 0 ? softInk(context) : (state == 1 && isDark(context) ? Colors.black : Colors.white);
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
                border: Border.all(color: state == 0 ? b.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.9), width: state == 1 ? 3.5 : 2.5),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: state == 0 ? 0.05 : 0.16), blurRadius: state == 1 ? 16 : 9, offset: const Offset(0, 4))],
              ),
              child: ayah
                  ? Text(stage.mark, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink))
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 6),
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
                  decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle, border: Border.all(color: b.withValues(alpha: 0.2))),
                  child: Icon(Sf.lock_rounded, size: 12, color: softInk(context)),
                ),
              ),
            if (stage.gift)
              PositionedDirectional(
                top: -4,
                start: -4,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: state == 2 ? _kGreen : const Color(0xFFA8433A), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: Icon(state == 2 ? Sf.check_rounded : Sf.celebration_rounded, size: 13, color: Colors.white),
                ),
              ),
          ]),
          const SizedBox(height: 3),
          SizedBox(
            height: 14,
            child: state == 2
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var k = 0; k < 3; k++) Icon(k < stars ? Sf.star_rounded : Sf.star_border_rounded, size: 13, color: kGoldDeep),
                  ])
                : (state == 1 ? Text(tr('ابدأ'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: b, height: 1.1)) : null),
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
    AudioCtl.I.addListener(_onAudio);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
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
    _right = false;
    _heard = 0;
    _said = '';
    _tries = 0;
    _placed.clear();
    final s = step;
    if (s.kind == 'order') _order = [for (var k = 0; k < s.show.length; k++) k]..shuffle(_rnd);
    setState(() {});
    if (s.kind == 'learn' || s.kind == 'pick' || s.kind == 'rule') _speak();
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
      final c = _clipOf(part);
      if (c != null && await AudioCtl.I.clip(c)) continue;
      await Tts.I.speak(part);
    }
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

  void _pick(String c) {
    if (_right) return;
    final ok = c == step.answer;
    setState(() {
      _picked = c;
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
    final b = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(tr(stage.title), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _finished
            ? _Done(stage: stage, stars: KidsStore.I.stars[widget.index] ?? 1, hasNext: widget.index + 1 < KidsStore.I.road.length, onNext: () {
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
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(color: k < _i ? kGold : (k == _i ? b : b.withValues(alpha: 0.16)), borderRadius: BorderRadius.circular(4)),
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
    );
  }

  Widget _speaker({double size = 64}) => Pulse(
        low: 0.92,
        child: GestureDetector(onTap: _speak, child: Orb(Sf.volume_up_rounded, brownOf(context), size: size)),
      );

  Widget _body(BuildContext context) {
    final s = step;
    final b = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    switch (s.kind) {
      case 'learn':
        final letter = stage.kind == KidKind.letter;
        return Column(children: [
          const Spacer(),
          SoftCard(
            radius: 34,
            padding: const EdgeInsets.fromLTRB(26, 10, 26, 26),
            child: letter
                ? Text(s.show.first, style: _quran(150, color: _ink(context), height: 1.35))
                : Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                    for (final f in s.show) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(f, style: _quran(s.show.length == 1 ? 130 : 76, color: _ink(context), height: 1.5))),
                  ]),
          ),
          const SizedBox(height: 18),
          if (letter && s.show.length > 1)
            Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.rtl, children: [
              for (var k = 1; k < s.show.length; k++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: 74,
                  padding: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: b.withValues(alpha: 0.14))),
                  child: Column(children: [
                    Text(s.show[k], style: _quran(36, color: _ink(context), height: 1.5)),
                    Text(tr(s.show.length == 2 ? 'في الآخر' : const ['', 'في الأول', 'في الوسط', 'في الآخر'][k]), style: TextStyle(fontSize: 11.5, color: softInk(context))),
                  ]),
                ),
            ]),
          const Spacer(),
          _speaker(size: 72),
          const SizedBox(height: 8),
          Text(tr('اضغط لتسمع'), style: TextStyle(fontSize: 13, color: softInk(context))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
            child: SoftButton(label: tr('التالي'), onTap: _next),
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
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Text(tr(s.note), textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 2.0, color: _ink(context), fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 16),
                Text(tr('أمثلة من القرآن'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: b)),
                const SizedBox(height: 8),
                for (final e in s.show)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.only(bottom: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: b.withValues(alpha: 0.14))),
                    child: Text(e, textDirection: TextDirection.rtl, style: _quran(36, color: _ink(context), height: 1.9)),
                  ),
              ]),
            ),
          ),
          _speaker(size: 56),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            child: SoftButton(label: tr('التالي'), onTap: _next),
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
          Pulse(
            low: 0.92,
            child: GestureDetector(
              onTap: _listen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: _listening ? 104 : 92,
                height: _listening ? 104 : 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _right ? _kGreen : (_listening ? _kRed : b),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 3),
                  boxShadow: [BoxShadow(color: (_listening ? _kRed : b).withValues(alpha: 0.35), blurRadius: _listening ? 28 : 14, offset: const Offset(0, 5))],
                ),
                child: Icon(_right ? Sf.check_rounded : Sf.mic_rounded, size: 40, color: Colors.white),
              ),
            ),
          ),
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
              for (final c in s.choices)
                Pulse(
                  low: 0.94,
                  child: GestureDetector(
                    onTap: () => _pick(c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: word ? double.infinity : 150,
                      height: word ? 86 : 132,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: _picked == c ? (c == s.answer ? _kGreen : _kRed).withValues(alpha: 0.14) : cs.surface,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: _picked == c ? (c == s.answer ? _kGreen : _kRed) : b.withValues(alpha: 0.14), width: _picked == c ? 2.5 : 1.2),
                        boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x0F000000), blurRadius: 14, offset: Offset(0, 5))],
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
          const SizedBox(height: 10),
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
          Pulse(
            low: 0.92,
            child: GestureDetector(
              onTap: _listen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: _listening ? 104 : 92,
                height: _listening ? 104 : 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _right ? _kGreen : (_listening ? _kRed : b),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 3),
                  boxShadow: [BoxShadow(color: (_listening ? _kRed : b).withValues(alpha: 0.35), blurRadius: _listening ? 28 : 14, offset: const Offset(0, 5))],
                ),
                child: Icon(_right ? Sf.check_rounded : Sf.mic_rounded, size: 40, color: Colors.white),
              ),
            ),
          ),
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
                decoration: BoxDecoration(shape: BoxShape.circle, color: k < _heard ? kGold : b.withValues(alpha: 0.16)),
              ),
          ]),
          const SizedBox(height: 14),
          Pulse(low: 0.92, child: GestureDetector(onTap: _speak, child: Orb(Sf.play_arrow_rounded, b, size: 76))),
          const SizedBox(height: 8),
          Text(tr(enough ? 'أعد الاستماع متى شئت' : 'اضغط لتسمع الآية'), style: TextStyle(fontSize: 13, color: softInk(context))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 18),
            child: Opacity(opacity: enough ? 1 : 0.4, child: SoftButton(label: tr('التالي'), onTap: enough ? _next : null)),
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
              color: cs.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _right ? _kGreen : b.withValues(alpha: 0.14), width: _right ? 2.5 : 1.2),
            ),
            child: Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, spacing: 8, children: [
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
                            color: _picked == '$k' ? _kRed.withValues(alpha: 0.14) : cs.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _picked == '$k' ? _kRed : b.withValues(alpha: 0.16), width: 1.3),
                            boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 4))],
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
          Pulse(low: 0.92, child: GestureDetector(onTap: () => AudioCtl.I.playRange(stage.g, stage.g, forceAyah: true), child: Orb(Sf.volume_up_rounded, b, size: 50))),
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
  const _Done({required this.stage, required this.stars, required this.hasNext, required this.onNext});
  @override
  Widget build(BuildContext context) {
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
              child: Icon(k < stars ? Sf.star_rounded : Sf.star_border_rounded, size: k == 1 ? 84 : 66, color: k < stars ? kGold : softInk(context).withValues(alpha: 0.4)),
            ),
          ),
      ]),
      const SizedBox(height: 18),
      Text(tr('أحسنت'), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(tr('أتممت') + ' ${tr(stage.title)}', style: TextStyle(fontSize: 16, color: softInk(context))),
      if (stage.gift) ...[
        const SizedBox(height: 26),
        const Orb(Sf.celebration_rounded, Color(0xFFA8433A), size: 70),
        const SizedBox(height: 10),
        Text(tr('هدية جديدة في رصيدك'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      ],
      const Spacer(),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
        child: SoftButton(label: tr(hasNext ? 'المرحلة التالية' : 'تمّ'), onTap: hasNext ? onNext : () => Navigator.pop(context)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
        child: SoftButton(label: tr('العودة إلى الطريق'), soft: true, onTap: () => Navigator.pop(context)),
      ),
    ]);
  }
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
        return Scaffold(
          appBar: GlassAppBar(title: Text(tr('وليّ الأمر'))),
          body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
            Row(children: [
              _Count(Sf.flag_rounded, const Color(0xFF8A5E24), ar(st.done), tr('مرحلة أتمّها')),
              const SizedBox(width: 8),
              _Count(Sf.star_rounded, kGoldDeep, ar(st.starsAll), tr('نجمة')),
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
                            decoration: BoxDecoration(color: secs[k] == 0 ? b.withValues(alpha: 0.14) : (k == 6 ? b : kGold), borderRadius: BorderRadius.circular(6)),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
              child: Text(
                tr('لمنع الخروج من التطبيق كله: افتح إعدادات الآيفون، ثم «تسهيلات الاستخدام»، ثم «الوصول الموجَّه» وشغّله. وبعدها اضغط الزر الجانبي ثلاث مرات والطفل داخل الوضع.'),
                style: TextStyle(fontSize: 12.5, height: 1.9, color: softInk(context)),
              ),
            ),
          ]),
        );
      },
    );
  }
}
