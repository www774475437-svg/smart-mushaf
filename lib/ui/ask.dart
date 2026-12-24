import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/ask.dart';
import '../services/ask_guide.dart' show kAskShotsBase;
import '../services/cloud.dart';
import '../services/settings.dart';
import 'account.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'majlis.dart' show agoText, askSure, askText;
import 'mushaf_ayah.dart';
import 'page_route.dart';
import 'reader.dart';

/// The assistant's own calm colour, wherever it shows.
const kAskTone = Color(0xFF2F6C8A);

/// «تجريبي»: the small mark beside the assistant's name; a press says what that means.
class AskTrialChip extends StatelessWidget {
  const AskTrialChip({super.key});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showAskTrial(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: kAskTone.withValues(alpha: isDark(context) ? 0.30 : 0.13), borderRadius: BorderRadius.circular(10)),
          child: Text(tr('تجريبي'),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.5, color: isDark(context) ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone)),
        ),
      );
}

/// What «تجريبي» means, said plainly: it may err, it guides and gives no rulings.
void showAskTrial(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) {
      const points = [
        (Sf.info_outline_rounded, 'قد يخطئ', 'في الجواب، أو في مكان شيء من التطبيق. تحقّق مما يهمّك.'),
        (Sf.menu_book_rounded, 'يجيب من كتب التطبيق', 'ومن دليله، ويذكر الآية بموضعها، والتطبيق يعرضها من مصحفه.'),
        (Sf.school_rounded, 'للإرشاد لا للفتوى', 'في الأحكام ومسائل الخلاف ارجع إلى أهل العلم.'),
        (Sf.person_outline_rounded, 'محادثاتك في هاتفك وحده', 'تجدها في «محادثاتي»، وتثبّت منها وتمحو ما شئت.'),
      ];
      final soft = softInk(c);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SheetHeader(title: tr('مساعد تبيان'), sub: tr('نسخة تجريبية'), onClose: () => Navigator.pop(c)),
            const SizedBox(height: 4),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < points.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: Theme.of(c).colorScheme.outlineVariant.withValues(alpha: 0.4)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: kAskTone.withValues(alpha: isDark(c) ? 0.26 : 0.11), shape: BoxShape.circle),
                        child: Icon(points[i].$1, size: 20, color: isDark(c) ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr(points[i].$2), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
                          Text(tr(points[i].$3), style: TextStyle(fontSize: 13.5, height: 1.7, color: soft)),
                        ]),
                      ),
                    ]),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 14),
            SoftButton(label: tr('فهمت'), height: 50, onTap: () => Navigator.pop(c)),
          ]),
        ),
      );
    },
  );
}

/// The way in to the assistant on «تصفح»: its name with «تجريبي», a line about it, and a place that
/// looks like the place of writing. The developer may hide it from his box.
class AskCard extends StatefulWidget {
  const AskCard({super.key});
  @override
  State<AskCard> createState() => _AskCardState();
}

class _AskCardState extends State<AskCard> {
  @override
  void initState() {
    super.initState();
    AskStore.I.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AskStore.I, Cloud.I]),
        builder: (context, _) {
          final a = AskStore.I;
          if (a.hide && !Cloud.I.isDev) return const SizedBox.shrink();
          void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AskScreen()));
          final dark = isDark(context);
          // white first, with only a breath of the assistant's blue in it
          final face = Color.alphaBlend(kAskTone.withValues(alpha: dark ? 0.10 : 0.035), Theme.of(context).colorScheme.surface);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: SoftCard(
              color: face,
              radius: 22,
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              onTap: open,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const AskMark(size: 36),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.35))),
                        const SizedBox(width: 8),
                        const AskTrialChip(),
                      ]),
                      Text(tr('يدلّك على ما في التطبيق، ويجيبك من كتبه'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: softInk(context), height: 1.5)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 7),
                Container(
                  height: 36,
                  padding: const EdgeInsetsDirectional.fromSTEB(15, 0, 4, 0),
                  decoration: BoxDecoration(
                    color: kAskTone.withValues(alpha: dark ? 0.14 : 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: kAskTone.withValues(alpha: dark ? 0.22 : 0.12)),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(a.name.isEmpty ? tr('اكتب سؤالك…') : '${tr('بماذا أعينك يا')} ${a.name}؟', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: softInk(context)))),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kAskTone.withValues(alpha: 0.62), kAskTone.withValues(alpha: 0.90)]),
                      ),
                      child: const Icon(Sf.arrow_upward_rounded, color: Colors.white, size: 16),
                    ),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

/// «اسأل تبيان»: the talk with the assistant. [g]: the ayah it was opened from; [first]: a question
/// to send at once.
class AskScreen extends StatefulWidget {
  final int? g;
  final String? first;
  const AskScreen({super.key, this.g, this.first});
  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> with SingleTickerProviderStateMixin {
  final _c = TextEditingController();
  final _focus = FocusNode();
  AskStore get a => AskStore.I;
  late int? _g = widget.g;

  /// «محادثاتي» lies under the talk, at the side the page begins from: the talk is drawn aside by the
  /// finger (or by the three lines) and what was under it shows, the talk staying in sight at the edge
  /// as a card with round corners. 0: closed; 1: open.
  late final AnimationController _drawer = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  bool _open = false;

  void _openDrawer() {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    _drawer.animateTo(1, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  void _closeDrawer() => _drawer.animateBack(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    a.load().then((_) {
      if (!mounted) return;
      a.welcome();
      final f = widget.first;
      if (f != null && f.trim().isNotEmpty) _send(f);
    });
    // open is how far the talk has moved, not which way it last went: a closed list must take no
    // press meant for the talk's own buttons
    _drawer.addListener(() {
      final o = _drawer.value > 0.004;
      if (o != _open && mounted) setState(() => _open = o);
    });
  }

  @override
  void dispose() {
    _drawer.dispose();
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final t = (text ?? _c.text).trim();
    if (t.isEmpty || a.busy) return;
    _c.clear();
    HapticFeedback.selectionClick();
    final g = _g;
    _g = null;
    a.send(t, g: g);
  }

  static const _starts = [
    (Sf.menu_book_rounded, 'كيف أبدأ ختمة؟'),
    (Sf.search_rounded, 'أين أجد معنى كلمة في المصحف؟'),
    (Sf.mic_rounded, 'كيف أسمّع حفظي؟'),
    (Sf.lightbulb_outline_rounded, 'ما معنى آية الكرسي؟'),
    (Sf.headphones_rounded, 'كيف أغيّر القارئ؟'),
  ];

  void _new() {
    if (a.busy) return;
    HapticFeedback.selectionClick();
    a.newTalk();
    a.welcome();
    _g = null;
  }

  /// «محادثاتي»: his talks, shown beside the talk as the great assistants keep theirs.
  void _talks() => _open ? _closeDrawer() : _openDrawer();

  /// A few questions to begin with, from the small lamp beside the place of writing.
  void _ideas() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetHeader(title: tr('أسئلة للبدء')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final s in _starts)
                _StartRow(icon: s.$1, text: tr(s.$2), onTap: () {
                  Navigator.pop(c);
                  _send(tr(s.$2));
                }),
            ]),
          ),
        ]),
      ),
    );
  }

  /// The face of a talk before its first question: a greeting in the middle of the page, large and
  /// calm, and a few questions to begin with under it.
  Widget _hero(BuildContext context) {
    final soft = softInk(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).colorScheme.surface,
              border: Border.all(color: kAskTone.withValues(alpha: 0.22), width: 1.5),
              boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 5))],
            ),
            child: const Icon(Sf.question_answer_rounded, color: kAskTone, size: 29),
          ),
          const SizedBox(height: 18),
          Text(a.name.isEmpty ? tr('السلام عليكم ورحمة الله') : '${tr('السلام عليكم يا')} ${a.name}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, height: 1.45)),
          const SizedBox(height: 6),
          Text(tr(a.name.isEmpty ? 'أنا مساعد تبيان: أدلّك على ما في التطبيق، وأجيبك من كتبه. بماذا أناديك؟' : 'بماذا أعينك اليوم؟'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, height: 1.75, color: soft)),
          const SizedBox(height: 22),
          for (final s in _starts) _StartRow(icon: s.$1, text: tr(s.$2), onTap: () => _send(tr(s.$2))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final sendFace = dark ? const Color(0xFFF1EEE7) : const Color(0xFF1F1B14);
    final w = MediaQuery.sizeOf(context).width;
    // the list takes most of the width, and the talk stays in sight beside it
    final dw = math.min(w * 0.86, 430.0);
    // the side the talk is drawn to: away from where the page begins
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final chat = ListenableBuilder(
      listenable: Listenable.merge([a, Cloud.I]),
      builder: (context, _) {
        final l = a.msgs;
        final ay = _g == null ? null : QuranData.I.ayahs[_g!];
        // nothing asked yet: the greeting stands in the middle instead of a lone line at the foot
        final fresh = !a.busy && !l.any((m) => m.mine);
        final note = a.left == null ? tr('مساعد تبيان تجريبي، وقد يخطئ. راجع أهل العلم في الأحكام.') : '${tr('بقي لك اليوم')} ${ar(a.left!)} • ${tr('مساعد تجريبي، وقد يخطئ')}';
        return Scaffold(
          appBar: GlassAppBar(
            title: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              const AskTrialChip(),
            ]),
            actions: [
              IconButton(tooltip: tr('محادثاتي'), icon: const Icon(Sf.menu_rounded), onPressed: _talks),
              IconButton(tooltip: tr('محادثة جديدة'), icon: const Icon(Sf.edit_note_rounded), onPressed: fresh ? null : _new),
            ],
          ),
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: fresh
                    ? _hero(context)
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                        // the word about the assistant, then what is on its way, then the talk
                        itemCount: l.length + 1 + (a.busy ? 1 : 0),
                        itemBuilder: (context, i) {
                          if (i == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 14, bottom: 2),
                              child: Text(note, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: soft, height: 1.6)),
                            );
                          }
                          if (a.busy && i == 1) return const Align(alignment: AlignmentDirectional.centerStart, child: _Typing());
                          final k = l.length - 1 - (i - 1 - (a.busy ? 1 : 0));
                          return _Bubble(l[k], last: k == l.length - 1 && !a.busy, onRetry: a.retry);
                        },
                      ),
              ),
              if (!Cloud.I.signedIn)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: SoftCard(
                    radius: 18,
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen())),
                    child: Row(children: [
                      Icon(Sf.person_outline_rounded, color: kAskTone, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(tr('ادخل بحسابك ليجيبك المساعد الذكي؛ وبدونه يجيبك دليل التطبيق.'), style: const TextStyle(fontSize: 13, height: 1.6))),
                      const FwdIcon(size: 20),
                    ]),
                  ),
                ),
              if (ay != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                  child: Row(children: [
                    Icon(Sf.menu_book_rounded, size: 15, color: kAskTone),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${tr('سؤالك عن')} ${surahName(ay.s)}: ${ar(ay.a)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft))),
                  ]),
                ),
              // the place of writing: one wide white pane with round ends, the lamp of ready questions
              // at its start and the dark round button that sends at its end
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: cs.onSurface.withValues(alpha: dark ? 0.14 : 0.07)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.30 : 0.07), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    _Round(
                      icon: Sf.lightbulb_outline_rounded,
                      tip: tr('أسئلة للبدء'),
                      face: cs.onSurface.withValues(alpha: dark ? 0.10 : 0.055),
                      ink: cs.onSurface,
                      onTap: _ideas,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _c,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 900,
                        textInputAction: TextInputAction.newline,
                        style: const TextStyle(fontSize: 16.5, height: 1.5),
                        decoration: InputDecoration(
                          hintText: tr('اسأل تبيان'),
                          counterText: '',
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Round(
                      icon: Sf.arrow_upward_rounded,
                      tip: tr('أرسل'),
                      face: a.busy ? sendFace.withValues(alpha: 0.35) : sendFace,
                      ink: dark ? const Color(0xFF1F1B14) : Colors.white,
                      onTap: a.busy ? null : _send,
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        );
      },
    );
    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (did, _) {
        if (!did) _closeDrawer();
      },
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Stack(children: [
          // under the talk: his talks, built only while they show
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: dw,
            child: _open ? Material(type: MaterialType.transparency, child: AskTalksPane(onDone: _closeDrawer)) : const SizedBox.shrink(),
          ),
          // the talk itself: it moves aside as one card, its corners rounding as it goes
          AnimatedBuilder(
            animation: _drawer,
            child: RepaintBoundary(child: chat),
            builder: (context, child) {
              final t = _drawer.value;
              final r = BorderRadius.circular(40 * t);
              return Transform.translate(
                offset: Offset(sign * dw * t, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(borderRadius: r, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18 * t), blurRadius: 34, offset: const Offset(0, 6))]),
                  child: ClipRRect(borderRadius: r, clipBehavior: t == 0 ? Clip.none : Clip.antiAlias, child: child),
                ),
              );
            },
          ),
          // what shows of the talk while the list is open: a press on it brings the talk back
          PositionedDirectional(
            end: 0,
            top: 0,
            bottom: 0,
            width: w - dw,
            child: IgnorePointer(ignoring: !_open, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closeDrawer)),
          ),
          // the finger draws the talk aside and back, from anywhere but the two edges of the screen
          // (those stay the page's own way back); what lies under still takes its presses
          Positioned(
            left: 30,
            right: 30,
            top: MediaQuery.paddingOf(context).top + kToolbarHeight + 6,
            bottom: _open ? 0 : MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom + 150,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              onHorizontalDragUpdate: (d) => _drawer.value = (_drawer.value + sign * d.delta.dx / dw).clamp(0.0, 1.0),
              onHorizontalDragEnd: (d) {
                final v = sign * d.velocity.pixelsPerSecond.dx;
                final to = v.abs() > 320 ? (v > 0 ? 1.0 : 0.0) : (_drawer.value > 0.5 ? 1.0 : 0.0);
                final far = (to - _drawer.value).abs();
                final dur = Duration(milliseconds: (220 * far + 90).round());
                to == 0 ? _drawer.animateBack(0, duration: dur, curve: Curves.easeOutCubic) : _drawer.animateTo(1, duration: dur, curve: Curves.easeOutCubic);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// The mark of «اسأل تبيان» on its card: a square in the assistant's own graded colour, glassy at its
/// top, with one clean bubble of speech drawn on it and three dots in the bubble, as of one writing.
class AskMark extends StatelessWidget {
  final double size;
  const AskMark({super.key, this.size = 46});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.31),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            // graded and see-through, as glass tinted with the assistant's colour
            colors: [kAskTone.withValues(alpha: 0.30), kAskTone.withValues(alpha: 0.58), kAskTone.withValues(alpha: 0.82)],
            stops: const [0, 0.5, 1],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.60), width: 1),
          boxShadow: [BoxShadow(color: kAskTone.withValues(alpha: 0.16), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: CustomPaint(painter: _AskMarkPaint()),
      );
}

class _AskMarkPaint extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    // a soft light across the top half
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.07, w * 0.06, w * 0.86, w * 0.40), Radius.circular(w * 0.26)),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.20), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromLTWH(0, 0, w, w * 0.46)),
    );
    // the bubble, with its small tail at the lower corner
    final b = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, w * 0.25, w * 0.60, w * 0.41), Radius.circular(w * 0.165));
    final tail = Path()
      ..moveTo(w * 0.30, w * 0.60)
      ..quadraticBezierTo(w * 0.29, w * 0.74, w * 0.21, w * 0.79)
      ..quadraticBezierTo(w * 0.37, w * 0.78, w * 0.46, w * 0.655)
      ..close();
    final face = Paint()..color = Colors.white.withValues(alpha: 0.96);
    canvas.drawShadow(Path()..addRRect(b), Colors.black.withValues(alpha: 0.35), w * 0.035, false);
    canvas.drawPath(tail, face);
    canvas.drawRRect(b, face);
    // three dots, fading as they go
    for (var k = 0; k < 3; k++) {
      canvas.drawCircle(Offset(w * (0.375 + 0.125 * k), w * 0.455), w * 0.041, Paint()..color = kAskTone.withValues(alpha: 1 - 0.27 * k));
    }
  }

  @override
  bool shouldRepaint(_AskMarkPaint o) => false;
}

/// A round button of the place of writing.
class _Round extends StatelessWidget {
  final IconData icon;
  final String tip;
  final Color face, ink;
  final VoidCallback? onTap;
  const _Round({required this.icon, required this.tip, required this.face, required this.ink, this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Material(
          color: face,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, color: ink, size: 22)),
          ),
        ),
      );
}

/// One ready question: its mark in a soft circle, and its words.
class _StartRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  const _StartRow({required this.icon, required this.text, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SoftCard(
          radius: 20,
          padding: const EdgeInsetsDirectional.fromSTEB(10, 9, 14, 9),
          onTap: onTap,
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: kAskTone.withValues(alpha: isDark(context) ? 0.26 : 0.11), shape: BoxShape.circle),
              child: Icon(icon, size: 19, color: isDark(context) ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5))),
          ]),
        ),
      );
}

/// «محادثاتي»: the page of his talks with the assistant, kept on the phone. Those he pinned stand
/// first under «المثبّتة», the rest under «الأخيرة», the newest first; a search looks through their
/// names and what was said in them; the dark round button at the foot begins a new talk. A long press
/// on a talk (or its three dots) pins it, names it, or deletes it.
class AskTalksPane extends StatefulWidget {
  /// A talk was chosen or begun: the list gives way to it.
  final VoidCallback onDone;
  const AskTalksPane({super.key, required this.onDone});
  @override
  State<AskTalksPane> createState() => _AskTalksPaneState();
}

class _AskTalksPaneState extends State<AskTalksPane> {
  AskStore get a => AskStore.I;
  bool _search = false, _pinOpen = true;
  String _q = '';

  void _open(AskTalk t) {
    a.openTalk(t.id);
    widget.onDone();
  }

  void _new() {
    HapticFeedback.selectionClick();
    a.newTalk();
    a.welcome();
    widget.onDone();
  }

  /// What can be done with a talk: a small window of glass that opens out of what was pressed, as the
  /// app's other choices do, not a sheet from the bottom.
  Future<void> _more(AskTalk t, BuildContext at) async {
    final box = at.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final v = await showGlassPick<String>(context, box.localToGlobal(Offset.zero) & box.size, [
      ('pin', tr(t.pin ? 'أزل التثبيت' : 'ثبّتها في الأعلى')),
      ('name', tr('غيّر اسمها')),
      ('del', tr('احذفها')),
    ], '');
    if (v == null || !mounted) return;
    if (v == 'pin') {
      a.pinTalk(t.id, !t.pin);
    } else if (v == 'name') {
      final n = await askText(context, 'اسم المحادثة', initial: t.title);
      if (n != null) a.renameTalk(t.id, n);
    } else if (v == 'del') {
      if (!await askSure(context, 'حذف هذه المحادثة؟', body: 'تُمحى من هاتفك ولا تعود.', ok: 'احذف')) return;
      a.removeTalk(t.id);
      if (a.msgs.isEmpty) a.welcome();
    }
  }

  Widget _head(String t, {bool? open, VoidCallback? onTap}) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 8, 8),
          child: Row(children: [
            Expanded(child: Text(tr(t), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: softInk(context)))),
            if (open != null) Icon(open ? Sf.keyboard_arrow_up_rounded : Sf.keyboard_arrow_down_rounded, size: 20, color: softInk(context)),
          ]),
        ),
      );

  // where each talk's «المزيد» stands, so its choices open out of it
  final _dots = <String, GlobalKey>{};

  Widget _row(AskTalk t, {bool mark = false}) {
    final on = t.id == a.curId;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: on ? cs.onSurface.withValues(alpha: isDark(context) ? 0.10 : 0.06) : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(t),
          onLongPress: () => _more(t, _dots[t.id]?.currentContext ?? context),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 2, 5),
            child: Row(children: [
              if (mark) ...[Icon(Sf.forum_outlined, size: 21, color: cs.onSurface.withValues(alpha: 0.75)), const SizedBox(width: 12)],
              Expanded(
                child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16.5, fontWeight: on ? FontWeight.w800 : FontWeight.w500, height: 1.6)),
              ),
              Builder(builder: (bc) => IconButton(key: _dots.putIfAbsent(t.id, () => GlobalKey()), tooltip: tr('المزيد'), icon: Icon(Sf.more_horiz_rounded, size: 20, color: softInk(context)), onPressed: () => _more(t, bc))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = dark ? const Color(0xFFF1EEE7) : const Color(0xFF1F1B14);
    return SafeArea(
      child: ListenableBuilder(
        listenable: a,
        builder: (context, _) {
          final n = normalizeAr(_q.trim());
          bool has(AskTalk t) => n.isEmpty || normalizeAr(t.title).contains(n) || t.msgs.any((m) => normalizeAr(m.text).contains(n));
          final pins = [for (final t in a.pinned) if (has(t)) t];
          final rest = [for (final t in a.recent) if (has(t)) t];
          return Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 110),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 0, 6),
                  child: Row(children: [
                    Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.4))),
                    const SizedBox(width: 10),
                    const AskTrialChip(),
                    const Spacer(),
                    GlassCircle(
                      _search ? Sf.close_rounded : Sf.search_rounded,
                      size: 44,
                      tip: tr('بحث'),
                      onTap: () => setState(() {
                        _search = !_search;
                        if (!_search) _q = '';
                      }),
                    ),
                  ]),
                ),
                if (_search)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
                    child: TextField(
                      autofocus: true,
                      onChanged: (v) => setState(() => _q = v),
                      decoration: InputDecoration(
                        hintText: tr('ابحث في محادثاتك'),
                        prefixIcon: const Icon(Sf.search_rounded),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                if (pins.isNotEmpty) ...[
                  _head('المثبّتة', open: _pinOpen, onTap: () => setState(() => _pinOpen = !_pinOpen)),
                  if (_pinOpen)
                    for (final t in pins) _row(t, mark: true),
                ],
                if (rest.isNotEmpty) ...[
                  _head('الأخيرة'),
                  for (final t in rest) _row(t),
                ],
                if (pins.isEmpty && rest.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 70, 24, 0),
                    child: Column(children: [
                      Icon(Sf.forum_outlined, size: 40, color: softInk(context).withValues(alpha: 0.7)),
                      const SizedBox(height: 14),
                      Text(tr(n.isEmpty ? 'لا محادثات بعد. اسأل سؤالك الأول، ويبقى هنا لتعود إليه.' : 'لا محادثة فيها هذه الكلمة.'),
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.8, color: softInk(context))),
                    ]),
                  ),
                if (pins.isNotEmpty || rest.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Text(tr('تبقى محادثاتك في هاتفك وحده'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: softInk(context))),
                  ),
              ],
            ),
            // a new talk: the dark round button at the foot, as in the great assistants
            PositionedDirectional(
              end: 20,
              bottom: 22,
              child: Tooltip(
                message: tr('محادثة جديدة'),
                child: Material(
                  color: face,
                  shape: const CircleBorder(),
                  elevation: 6,
                  shadowColor: Colors.black.withValues(alpha: 0.35),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _new,
                    child: SizedBox(width: 60, height: 60, child: Icon(Sf.edit_note_rounded, size: 27, color: dark ? const Color(0xFF1F1B14) : Colors.white)),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// One line of the talk. His own stands in a soft pane at the start side; the assistant's is written
/// on the page itself with no pane round it, as in the great assistants, with the ayahs it names shown
/// from the mushaf, and under it the small ways to copy it, share it, or ask again.
class _Bubble extends StatelessWidget {
  final AskMsg m;
  final bool last;
  final VoidCallback? onRetry;
  const _Bubble(this.m, {this.last = false, this.onRetry});

  static final _ref = RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]');

  /// The ayahs an answer names, in the order they come, each once.
  List<int> _ayahs() {
    final q = QuranData.I;
    final out = <int>[];
    for (final x in _ref.allMatches(m.text)) {
      final s = int.parse(x.group(1)!), a = int.parse(x.group(2)!);
      if (s < 1 || s > 114 || a < 1 || a > q.surahCount[s]) continue;
      final g = q.gOf(s, a);
      if (!out.contains(g)) out.add(g);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final soft = softInk(context);
    if (m.mine) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.80),
          margin: const EdgeInsets.only(top: 14, bottom: 6),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: dark ? 0.12 : 0.065), borderRadius: BorderRadius.circular(22)),
          child: Text(m.text, style: const TextStyle(fontSize: 16, height: 1.7)),
        ),
      );
    }
    final gs = _ayahs();
    final plain = m.text.replaceAllMapped(_ref, (x) {
      final s = int.parse(x.group(1)!);
      return s >= 1 && s <= 114 ? '(${surahName(s)}: ${x.group(2)})' : '';
    }).replaceAll('**', '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        _AskText(m.text),
        if (m.pic.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _Shot(m.pic)),
        for (final g in gs.take(3))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
              color: kAskTone.withValues(alpha: dark ? 0.18 : 0.07),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => MushafScreen.open(context, QuranData.I.ayahs[g].page, flashG: g),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    MushafAyah(g, size: 20, ink: cs.onSurface, dark: dark),
                    const SizedBox(height: 4),
                    Row(children: [
                      Expanded(child: Text(QuranData.I.ayahs[g].ref, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone))),
                      Text(tr('افتح في المصحف'), style: TextStyle(fontSize: 11.5, color: soft)),
                      FwdIcon(size: 16, color: soft),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        // «لم أفهم، أرني»: under the answer to a question about a place in the app
        if (last && AskStore.I.shotNow != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
              color: kAskTone.withValues(alpha: dark ? 0.24 : 0.10),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  HapticFeedback.selectionClick();
                  AskStore.I.showMe();
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 14, 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Sf.image_outlined, size: 18, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone),
                    const SizedBox(width: 8),
                    Text(tr('لم أفهم، أرني صورة'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: dark ? Color.lerp(kAskTone, Colors.white, 0.45) : kAskTone)),
                  ]),
                ),
              ),
            ),
          ),
        if (!m.own)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (!m.own) ...[
                _Small(Sf.copy_rounded, tr('نسخ'), () {
                  Clipboard.setData(ClipboardData(text: plain));
                  toast(context, tr('نُسخ الجواب'));
                }),
                _Small(Sf.ios_share_rounded, tr('مشاركة'), () => Share.share('$plain\n\n— ${tr('مساعد تبيان (تجريبي)')}')),
                _Small(m.vote > 0 ? Sf.thumb_up_alt_rounded : Sf.thumb_up_alt_outlined, tr('جواب نافع'), () => AskStore.I.vote(m, 1), on: m.vote > 0),
                _Small(m.vote < 0 ? Sf.thumb_up_alt_rounded : Sf.thumb_up_alt_outlined, tr('جواب غير نافع'), () => AskStore.I.vote(m, -1), on: m.vote < 0, down: true),
              ],
            ]),
          ),
      ]),
    );
  }
}

/// A picture of one of the app's pages, shown in the talk as a small phone; a press opens it large.
/// It is brought from the app's store when asked for, so the app itself grows by nothing.
class _Shot extends StatelessWidget {
  final String name;
  const _Shot(this.name);

  Widget _pic(BuildContext context, {BoxFit fit = BoxFit.cover}) => Image.network(
        '$kAskShotsBase$name.jpg',
        fit: fit,
        loadingBuilder: (c, child, p) => p == null ? child : const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
        errorBuilder: (c, _, __) => Center(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(tr('تعذّر جلب الصورة. تأكد من الإنترنت.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: softInk(c))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => Scaffold(
                appBar: GlassAppBar(),
                body: SafeArea(child: Center(child: InteractiveViewer(maxScale: 4, child: _pic(context, fit: BoxFit.contain)))),
              ))),
      child: Container(
        width: 264,
        height: 264 * 1350 / 1080,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cs.onSurface.withValues(alpha: 0.10), width: 1),
          boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: _pic(context),
      ),
    );
  }
}

class _Small extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;

  /// Chosen (a liked answer), and turned over (the thumb that points down).
  final bool on, down;
  const _Small(this.icon, this.tip, this.onTap, {this.on = false, this.down = false});
  @override
  Widget build(BuildContext context) {
    final i = Icon(icon, color: on ? Theme.of(context).colorScheme.onSurface : softInk(context));
    return IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
      padding: EdgeInsets.zero,
      iconSize: 19,
      onPressed: onTap,
      icon: down ? Transform.flip(flipY: true, child: i) : i,
    );
  }
}

/// An answer's words, set in order: its paragraphs, its points each on a line with a dot, what it
/// marks strong written strong, and an ayah it names written as its place (a press opens the mushaf).
class _AskText extends StatelessWidget {
  final String text;
  const _AskText(this.text);

  static final _mark = RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]|\*\*(.+?)\*\*');

  List<InlineSpan> _spans(BuildContext context, String line) {
    final out = <InlineSpan>[];
    var at = 0;
    final tone = isDark(context) ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
    for (final x in _mark.allMatches(line)) {
      if (x.start > at) out.add(TextSpan(text: line.substring(at, x.start)));
      if (x.group(3) != null) {
        out.add(TextSpan(text: x.group(3), style: const TextStyle(fontWeight: FontWeight.w800)));
      } else {
        final s = int.parse(x.group(1)!), a = int.parse(x.group(2)!);
        final q = QuranData.I;
        if (s >= 1 && s <= 114 && a >= 1 && a <= q.surahCount[s]) {
          final g = q.gOf(s, a);
          out.add(TextSpan(
            text: '${surahName(s)}: ${ar(a)}',
            style: TextStyle(fontWeight: FontWeight.w800, color: tone),
            recognizer: TapGestureRecognizer()..onTap = () => MushafScreen.open(context, q.ayahs[g].page, flashG: g),
          ));
        }
      }
      at = x.end;
    }
    if (at < line.length) out.add(TextSpan(text: line.substring(at)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 15.5, height: 1.8, color: Theme.of(context).colorScheme.onSurface, fontFamily: DefaultTextStyle.of(context).style.fontFamily);
    final rows = <Widget>[];
    for (final raw in text.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 6));
        continue;
      }
      final t = line.trimLeft();
      final point = t.startsWith('- ') || t.startsWith('• ') || t.startsWith('* ');
      final body = point ? t.substring(2) : t.replaceFirst(RegExp(r'^#+\s*'), '');
      final rich = Text.rich(TextSpan(style: style, children: _spans(context, body)));
      rows.add(point
          ? Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 11, end: 9),
                  child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: kAskTone, shape: BoxShape.circle)),
                ),
                Expanded(child: rich),
              ]),
            )
          : rich);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: rows);
  }
}

/// Three quiet dots while the answer is on its way.
class _Typing extends StatefulWidget {
  const _Typing();
  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(20)),
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kAskTone.withValues(alpha: 0.25 + 0.65 * (1 - ((_a.value * 3 - i).abs().clamp(0.0, 1.5) / 1.5))),
                ),
              ),
          ]),
        ),
      );
}

/// The developer's word on the assistant, in his box: stopped or running, shown or hidden on «تصفح»,
/// and how many questions a reader has each day.
class AskDevCard extends StatelessWidget {
  const AskDevCard({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AskStore.I,
        builder: (context, _) {
          final a = AskStore.I;
          return GroupCard(title: tr('مساعد تبيان'), children: [
            SwitchListTile(
              secondary: const IconSquare(Sf.question_answer_rounded, kAskTone),
              title: Text(tr('المساعد يعمل'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(tr('إيقافه يُبقي دليل التطبيق وحده')),
              value: !a.off,
              onChanged: (v) => a.setConf(off: !v),
            ),
            SwitchListTile(
              secondary: const IconSquare(Sf.visibility_rounded, kAskTone),
              title: Text(tr('يظهر في التطبيق'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(tr('إخفاؤه يزيل بطاقته من «تصفح» وزرّه من البحث ومن لوح الآية، عند الجميع')),
              value: !a.hide,
              onChanged: (v) => a.setConf(hide: !v),
            ),
            GroupTile(
              icon: Sf.pin_rounded,
              color: kAskTone,
              title: tr('أسئلة كل قارئ في اليوم'),
              subtitle: ar(a.cap),
              onTap: () async {
                final v = await askText(context, 'أسئلة كل قارئ في اليوم', initial: '${a.cap}', type: TextInputType.number);
                final n = int.tryParse((v ?? '').trim());
                if (n != null && n >= 0 && n <= 500) a.setConf(cap: n);
              },
            ),
          ]);
        },
      );
}
