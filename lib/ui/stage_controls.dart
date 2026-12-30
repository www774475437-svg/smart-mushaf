import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/stage_export.dart';
import '../services/tr.dart';
import 'books.dart' show cardBeige, labelBrown, quoteRed;
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'mushaf_ayah.dart';
import 'player.dart' show showWatchSetup;
import 'repeat_sheet.dart';
import 'watch_kit.dart' show watchSubTitle;

/// The screen locked from the video's settings (the same on the page and on the whole screen).
final ValueNotifier<bool> stageLocked = ValueNotifier(false);

/// The surah being recited.
int? _surahNow() {
  final a = AudioCtl.I;
  if (a.currentG != null) return QuranData.I.ayahs[a.currentG!].s;
  return a.surahPlaying;
}

String _clock(Duration d) {
  final s = d.inSeconds;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
  final two = ss.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$two' : '$m:$two';
}

/// The buttons over the video, as the phone's video players have them: a touch shows them and they go
/// by themselves a moment later. At the top the way down and, at the other end, the settings, the
/// screens to send to and the switch that goes on to the next surah by itself; in the middle the
/// ayah before, play and the ayah after; at the bottom the time, «تفسير» (the tafsir of the ayahs
/// beside the video) and the whole screen.
class StageOverlay extends StatefulWidget {
  final Widget stage;
  final bool full;
  final VoidCallback onDown;
  final VoidCallback onExpand;
  final VoidCallback onTafsir;
  final VoidCallback onSettings;

  /// The screen locked from the settings: touches do nothing until it is opened again.
  final ValueNotifier<bool> locked;

  /// On the whole screen: how far the buttons keep from each edge (the phone's corners, its camera, its line).
  final EdgeInsets inset;
  const StageOverlay(
      {super.key,
      required this.stage,
      required this.full,
      required this.onDown,
      required this.onExpand,
      required this.onTafsir,
      required this.onSettings,
      required this.locked,
      this.inset = EdgeInsets.zero});
  @override
  State<StageOverlay> createState() => StageOverlayState();
}

class StageOverlayState extends State<StageOverlay> {
  bool _show = false;
  bool _lockHint = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    AudioCtl.I.addListener(_on);
    widget.locked.addListener(_on);
  }

  @override
  void dispose() {
    _hide?.cancel();
    AudioCtl.I.removeListener(_on);
    widget.locked.removeListener(_on);
    super.dispose();
  }

  void _on() {
    if (mounted) setState(() {});
  }

  /// Shows the buttons for a while (they stay while the recitation is stopped).
  void show() {
    setState(() => _show = true);
    _arm();
  }

  void _arm() {
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 3200), () {
      if (mounted && AudioCtl.I.playing) setState(() => _show = false);
    });
  }

  void _tap() {
    if (widget.locked.value) {
      setState(() => _lockHint = true);
      _hide?.cancel();
      _hide = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _lockHint = false);
      });
      return;
    }
    setState(() => _show = !_show);
    if (_show) _arm();
  }

  Widget _round(IconData i, VoidCallback f, {double size = 50, double icon = 24, String? tip}) => Tooltip(
        message: tip == null ? '' : tr(tip),
        child: Pulse(
          low: 0.9,
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              f();
              _arm();
            },
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.42)),
              child: Icon(i, color: Colors.white, size: icon),
            ),
          ),
        ),
      );

  Widget _mark(IconData i, VoidCallback f, {double size = 23, String? tip}) => Tooltip(
        message: tip == null ? '' : tr(tip),
        child: InkResponse(
          radius: 24,
          onTap: () {
            HapticFeedback.selectionClick();
            f();
            _arm();
          },
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(i, color: Colors.white, size: size, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)]),
          ),
        ),
      );

  Widget _chip(Widget child, {VoidCallback? onTap}) => GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.42), borderRadius: BorderRadius.circular(16)),
          child: Center(child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final st = AppSettings.I;
    final locked = widget.locked.value;
    final visible = _show && !locked;
    const white = TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700);
    final airplay = !kIsWeb && Platform.isIOS;
    // on the whole screen the buttons stand inside the phone's rounded corners and clear of its camera
    final pad = widget.inset;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final padStart = rtl ? pad.right : pad.left, padEnd = rtl ? pad.left : pad.right;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      onDoubleTap: locked ? null : widget.onExpand,
      child: Stack(fit: StackFit.expand, children: [
        widget.stage,
        IgnorePointer(
          ignoring: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Stack(fit: StackFit.expand, children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x66000000), Color(0x33000000), Color(0x33000000), Color(0x73000000)],
                    stops: [0, 0.3, 0.7, 1],
                  ),
                ),
              ),
              // the way down, and at the other end the settings, the screens and the next surah by itself
              PositionedDirectional(top: 4 + pad.top, start: 6 + padStart, child: _mark(widget.full ? CupertinoIcons.chevron_down : CupertinoIcons.chevron_down, widget.onDown, tip: 'تصغير')),
              PositionedDirectional(
                top: 4 + pad.top,
                end: 6 + padEnd,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _AutoNext(on: st.continueNext, onChanged: (v) {
                    st.continueNext = v;
                    _arm();
                    toast(context, tr(v ? 'التشغيل التلقائي مفعّل' : 'التشغيل التلقائي متوقف'));
                  }),
                  const SizedBox(width: 4),
                  if (airplay) _mark(CupertinoIcons.tv, () => showScreens(context), size: 22, tip: 'عرض على شاشة أخرى'),
                  _mark(CupertinoIcons.gear_alt, widget.onSettings, size: 23, tip: 'الإعدادات'),
                ]),
              ),
              // the ayah before, play, the ayah after
              Center(
                child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                  _round(CupertinoIcons.forward_end_fill, a.previous, size: widget.full ? 56 : 48, icon: 21, tip: 'الآية السابقة'),
                  SizedBox(width: widget.full ? 40 : 26),
                  _round(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, a.toggle, size: widget.full ? 74 : 64, icon: 30),
                  SizedBox(width: widget.full ? 40 : 26),
                  _round(CupertinoIcons.backward_end_fill, a.next, size: widget.full ? 56 : 48, icon: 21, tip: 'الآية التالية'),
                ]),
              ),
              // the time and «تفسير», and the whole screen
              PositionedDirectional(
                bottom: 8 + pad.bottom,
                end: 10 + padEnd,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _chip(
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(tr('تفسير'), style: white),
                      const SizedBox(width: 4),
                      Icon(Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_left : CupertinoIcons.chevron_right, color: Colors.white, size: 13),
                    ]),
                    onTap: () {
                      _hide?.cancel();
                      widget.onTafsir();
                    },
                  ),
                  const SizedBox(width: 6),
                  _chip(StreamBuilder<Duration>(
                    stream: a.player.positionStream,
                    builder: (context, snap) {
                      final g = a.currentG;
                      if (!a.wholeFile && g != null) {
                        final ay = QuranData.I.ayahs[g];
                        return Text('${tr('الآية')} ${ar(ay.a)} / ${ar(QuranData.I.surahCount[ay.s])}', style: white);
                      }
                      final pos = snap.data ?? a.player.position;
                      final d = a.player.duration ?? Duration.zero;
                      return Text('${_clock(pos)} / ${_clock(d)}', textDirection: TextDirection.ltr, style: white);
                    },
                  )),
                ]),
              ),
              PositionedDirectional(
                bottom: 4 + pad.bottom,
                start: 6 + padStart,
                child: _mark(widget.full ? CupertinoIcons.fullscreen_exit : CupertinoIcons.fullscreen, widget.onExpand, size: 22, tip: 'الشاشة الكاملة'),
              ),
            ]),
          ),
        ),
        // locked: one touch shows the lock, and a touch on it opens the screen again
        if (locked)
          Align(
            alignment: const Alignment(0, 0.82),
            child: AnimatedOpacity(
              opacity: _lockHint ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: IgnorePointer(
                ignoring: !_lockHint,
                child: _chip(
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(CupertinoIcons.lock_fill, color: Colors.white, size: 15),
                    const SizedBox(width: 6),
                    Text(tr('الشاشة مقفلة · اضغط للفتح'), style: white),
                  ]),
                  onTap: () {
                    widget.locked.value = false;
                    setState(() => _lockHint = false);
                    show();
                  },
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The switch that goes on to the next surah by itself, as the video players have it: a small round
/// knob with the play mark that slides in its track.
class _AutoNext extends StatelessWidget {
  final bool on;
  final ValueChanged<bool> onChanged;
  const _AutoNext({required this.on, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tr('التشغيل التلقائي'),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!on);
        },
        child: Container(
          width: 52,
          height: 28,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: on ? 0.42 : 0.24), borderRadius: BorderRadius.circular(14)),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(shape: BoxShape.circle, color: on ? Colors.white : Colors.white.withValues(alpha: 0.75)),
              child: Icon(on ? CupertinoIcons.play_fill : CupertinoIcons.pause_fill, size: 12, color: const Color(0xFF1C1810)),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------
// The settings of the video

String _speedName(double v) => v == 1.0 ? 'عادية' : '${v.toString().replaceAll(RegExp(r'\.0$'), '')}×';

String _repeatName() {
  final st = AppSettings.I;
  if (st.repeatRange == 0) return 'متكرر';
  if (st.repeatAyah > 1) return 'الآية ×${ar(st.repeatAyah)}';
  if (st.repeatRange > 1) return 'المقطع ×${ar(st.repeatRange)}';
  return 'مرة واحدة';
}

/// The rows of the video's settings, as the phone's players list them: each with its mark, its name, what is
/// chosen now and the way into it. Shown in a sheet, or in the side pane of the whole screen.
class StageSettingsList extends StatefulWidget {
  final VoidCallback onLock;
  final VoidCallback onClose;

  /// Opens a list of choices in place (the side pane of the whole screen) instead of a sheet.
  final bool inPlace;
  const StageSettingsList({super.key, required this.onLock, required this.onClose, this.inPlace = false});
  @override
  State<StageSettingsList> createState() => _StageSettingsListState();
}

class _StageSettingsListState extends State<StageSettingsList> {
  /// A list of choices open in place: 'q' quality, 's' speed.
  String? _sub;

  static Color _tint(String title) => switch (title) {
        'سرعة التشغيل' => const Color(0xFFFF3B30),
        'الجودة' => const Color(0xFF8E8E93),
        'تحت الآية' => const Color(0xFFFF9500),
        'إعادة التشغيل' => const Color(0xFF34C759),
        'التشغيل التلقائي' => const Color(0xFF5856D6),
        'قفل الشاشة' => const Color(0xFF636366),
        _ => const Color(0xFF007AFF),
      };

  Widget _row(IconData i, String title, String value, VoidCallback onTap, {bool chevron = true, Widget? trailing}) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final soft = softInk(context);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 13, 14, 13),
        child: Row(children: [
          // as the iPhone's own Settings: each row's sign in white on its own coloured tile
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: _tint(title), borderRadius: BorderRadius.circular(8)),
            child: Icon(i, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(tr(title), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: ink))),
          if (value.isNotEmpty) Text(tr(value), style: TextStyle(fontSize: 14, color: soft, fontWeight: FontWeight.w600)),
          if (trailing != null) trailing,
          if (chevron) ...[const SizedBox(width: 6), FwdIcon(color: soft)],
        ]),
      ),
    );
  }

  Widget _choices<T>(String title, List<(T, String)> items, T now, ValueChanged<T> pick) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 16, 4),
        child: Row(children: [
          IconButton(
            onPressed: () => setState(() => _sub = null),
            icon: Icon(Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_right : CupertinoIcons.chevron_left, size: 20, color: ink),
          ),
          Text(tr(title), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
        ]),
      ),
      for (final it in items)
        InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            pick(it.$1);
            setState(() => _sub = null);
          },
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 13, 20, 13),
            child: Row(children: [
              SizedBox(width: 26, child: it.$1 == now ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: brownOf(context)) : null),
              const SizedBox(width: 10),
              Expanded(child: Text(tr(it.$2), style: TextStyle(fontSize: 16, fontWeight: it.$1 == now ? FontWeight.w800 : FontWeight.w600, color: ink))),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppSettings.I;
    final a = AudioCtl.I;
    if (_sub == 'q') {
      return _choices<int>('الجودة', const [(1080, '1080p · عالية'), (720, '720p'), (480, '480p · أصغر حجمًا')], StageExport.quality, (v) => StageExport.quality = v);
    }
    if (_sub == 's') {
      return _choices<double>('سرعة التشغيل', [for (final v in const [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]) (v, _speedName(v))], st.speed, (v) => a.setSpeed(v));
    }
    return ListenableBuilder(
      listenable: Listenable.merge([st, a]),
      builder: (context, _) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 6),
        _row(CupertinoIcons.slider_horizontal_3, 'الجودة', '${StageExport.quality}p', () => setState(() => _sub = 'q')),
        _row(CupertinoIcons.speedometer, 'سرعة التشغيل', _speedName(st.speed), () => setState(() => _sub = 's')),
        _row(CupertinoIcons.text_quote, 'تحت الآية', watchSubTitle(st.textOf('wSub')), () {
          widget.onClose();
          showWatchSetup(context, only: 0);
        }),
        _row(CupertinoIcons.repeat, 'إعادة التشغيل', _repeatName(), () {
          widget.onClose();
          showRepeatSheet(context);
        }),
        _row(CupertinoIcons.play_circle, 'التشغيل التلقائي', '', () => st.continueNext = !st.continueNext,
            chevron: false, trailing: Switch.adaptive(value: st.continueNext, onChanged: (v) => st.continueNext = v)),
        _row(CupertinoIcons.lock, 'قفل الشاشة', '', () {
          widget.onClose();
          widget.onLock();
        }, chevron: false),
        _row(CupertinoIcons.square_arrow_down, 'حفظ الفيديو في الصور', '${StageExport.quality}p', () {
          widget.onClose();
          saveStageVideo(context);
        }),
        const SizedBox(height: 8),
      ]),
    );
  }
}

/// The two ways to another screen. What is watched is drawn by the app on the phone itself, so it reaches a
/// television or a computer as the phone's own screen does, by the phone's mirroring, which no app may turn on
/// for its reader: the way to it is told here in three steps, and the pane says when the picture has reached it.
/// The voice alone may be sent from here.
Future<void> showScreens(BuildContext context) => showGlassPanel<void>(
      context,
      builder: (c) => SafeArea(top: false, bottom: false, child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 16), child: ScreensPane(onClose: () => Navigator.of(c).maybePop()))),
    );

class ScreensPane extends StatefulWidget {
  final VoidCallback onClose;

  /// For the pictures of the app's pages.
  final bool? peek;
  const ScreensPane({super.key, required this.onClose, this.peek});
  @override
  State<ScreensPane> createState() => _ScreensPaneState();
}

class _ScreensPaneState extends State<ScreensPane> {
  Timer? _look;
  late bool _there = widget.peek ?? false;

  Future<void> _see() async {
    final m = await StageExport.mirrored();
    if (mounted && m != _there) setState(() => _there = m);
  }

  @override
  void initState() {
    super.initState();
    if (widget.peek != null) return;
    _see();
    _look = Timer.periodic(const Duration(seconds: 1), (_) => _see());
  }

  @override
  void dispose() {
    _look?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final soft = softInk(context);
    const green = Color(0xFF2E8B63);
    Widget step(int n, String t) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: ink.withValues(alpha: 0.08)),
              child: Text('$n', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: ink, height: 1.2)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(tr(t), style: TextStyle(fontSize: 14.5, height: 1.6, color: ink))),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('الصورة والصوت على شاشة أخرى'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
      if (_there)
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 4),
          child: Row(children: [
            const Icon(Sf.check_circle_rounded, color: green, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Text(tr('الصورة تظهر الآن على الشاشة الأخرى. اقلب هاتفك على جنبه لتملأها.'), style: TextStyle(fontSize: 14.5, height: 1.6, color: ink))),
          ]),
        )
      else ...[
        step(1, 'افتح مركز التحكم: اسحب من أعلى الشاشة عند البطارية إلى أسفل.'),
        step(2, 'اضغط «انعكاس الشاشة»: مربّعان أحدهما فوق الآخر.'),
        step(3, 'اختر التلفاز أو الحاسوب، ثم ارجع إلى هنا واقلب هاتفك على جنبه.'),
      ],
      const SizedBox(height: 16),
      Divider(height: 1, color: ink.withValues(alpha: 0.10)),
      const SizedBox(height: 12),
      Text(tr('الصوت وحده'), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: ink)),
      const SizedBox(height: 2),
      Text(tr('إلى سماعة أو تلفاز، والصورة تبقى في هاتفك'), style: TextStyle(fontSize: 13, height: 1.6, color: soft)),
      const SizedBox(height: 10),
      SoftButton(
        label: tr('اختر السماعة'),
        icon: CupertinoIcons.speaker_2,
        height: 46,
        soft: true,
        onTap: () {
          widget.onClose();
          // the pane goes first, then the phone's own list comes
          Future.delayed(const Duration(milliseconds: 360), StageExport.route);
        },
      ),
    ]);
  }
}

/// The settings of the video in a sheet of glass.
/// It opens out of its button at the side, as the reading options of the mushaf do.
Future<void> showStageSettings(BuildContext context, {required VoidCallback onLock}) => showGlassPanel<void>(
      context,
      builder: (c) => SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: StageSettingsList(onLock: onLock, onClose: () => Navigator.of(c).maybePop()),
        ),
      ),
    );

/// Makes the video of the surah being recited, as the stage shows it, and keeps it in the photos; a sheet
/// shows how far it has gone and can stop it.
Future<void> saveStageVideo(BuildContext context) async {
  final s = _surahNow();
  if (s == null) {
    toast(context, tr('شغّل سورة أولًا'));
    return;
  }
  if (!StageExport.supported) {
    toast(context, tr('حفظ الفيديو متاح على الآيفون الآن، ويأتي على أندرويد قريبًا.'));
    return;
  }
  final r = AudioCtl.I.playingReciter ?? Reciters.I.current;
  final ex = StageExport.I;
  final nav = Navigator.of(context);
  final done = ex.run(s, r);
  showModalBottomSheet<void>(
    context: context,
    isDismissible: false,
    showDragHandle: true,
    builder: (c) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
        child: ListenableBuilder(
          listenable: ex,
          builder: (c, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${tr('فيديو سورة')} ${surahName(s)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${r.name}  ·  ${StageExport.quality}p', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: softInk(c))),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: ex.progress, minHeight: 8, color: brownOf(c), backgroundColor: brownOf(c).withValues(alpha: 0.15)),
            ),
            const SizedBox(height: 10),
            Text('${tr(ex.what.isEmpty ? 'يبدأ' : ex.what)}  ${ar(((ex.progress ?? 0) * 100).round())}%', textAlign: TextAlign.center, style: TextStyle(color: softInk(c), fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            // a word in a quiet gold: leaving now would undo what has been made
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: const Color(0xFFB8862B).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Text(tr('لا تخرج من التطبيق ولا تُغلق هذه النافذة حتى يكتمل الحفظ، وإلا أُلغي ما نزل.'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF9A6E1E), fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 14),
            SoftButton(label: tr('إيقاف'), icon: CupertinoIcons.stop_fill, soft: true, height: 48, onTap: ex.cancel),
          ]),
        ),
      ),
    ),
  );
  final err = await done;
  if (nav.mounted) nav.maybePop();
  if (context.mounted) toast(context, err ?? tr('حُفظ الفيديو في الصور'));
}

// ---------------------------------------------------------------------------------------------------------
// «تفسير»: the ayahs of the surah with their tafsir, beside the video

List<String> _chosenTafsirs() {
  final v = AppSettings.I.textOf('wTafs', 'muyassar');
  final ids = v.split(',').where((x) => x.isNotEmpty).toList();
  return ids.isEmpty ? ['muyassar'] : ids;
}

/// The ayahs of the surah being recited, each in the mushaf's own letters with the colours of tajweed and its
/// tafsir under it, from one tafsir or more; it follows the reciter, a touch on an ayah plays from it, and
/// a search finds a word in the ayahs or in their tafsir.
class StageTafsirPanel extends StatefulWidget {
  final VoidCallback onClose;
  const StageTafsirPanel({super.key, required this.onClose});
  @override
  State<StageTafsirPanel> createState() => _StageTafsirPanelState();
}

class _StageTafsirPanelState extends State<StageTafsirPanel> {
  final _items = ItemScrollController();
  final _q = TextEditingController();
  String _query = '';
  int? _followed;
  DateTime _touched = DateTime(2000);
  final Map<String, Future<String>> _texts = {};
  final Map<String, String> _plain = {};

  @override
  void initState() {
    super.initState();
    AudioCtl.I.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(jump: true));
  }

  @override
  void dispose() {
    AudioCtl.I.removeListener(_follow);
    _q.dispose();
    super.dispose();
  }

  List<int> _ayahs() {
    final s = _surahNow();
    if (s == null) return const [];
    final q = QuranData.I;
    return [for (var g = q.surahStart[s]; g <= q.surahEndG(s); g++) g];
  }

  void _follow({bool jump = false}) {
    if (!mounted) return;
    final g = AudioCtl.I.currentG;
    setState(() {});
    if (g == null || g == _followed || _query.isNotEmpty) return;
    // the reader is looking about: leave him where he is for a moment
    if (!jump && DateTime.now().difference(_touched).inSeconds < 6) return;
    final list = _ayahs();
    final i = list.indexOf(g);
    if (i < 0 || !_items.isAttached) return;
    _followed = g;
    if (jump) {
      _items.jumpTo(index: i);
    } else {
      _items.scrollTo(index: i, duration: const Duration(milliseconds: 520), curve: Curves.easeInOutCubic);
    }
  }

  Future<String> _text(String id, int g) => _texts.putIfAbsent('$id:$g', () async {
        final t = await TafsirService.I.get(id, g);
        _plain['$id:$g'] = normalizeAr(t);
        return t;
      });

  /// While searching, the tafsir of every ayah is read, so a word in it is found.
  Future<void> _readAll() async {
    for (final g in _ayahs()) {
      for (final id in _chosenTafsirs()) {
        try {
          await _text(id, g);
        } catch (_) {}
      }
      if (!mounted || _query.isEmpty) return;
    }
    if (mounted) setState(() {});
  }

  bool _hit(int g) {
    final q = normalizeAr(_query.trim());
    if (q.isEmpty) return true;
    if (normalizeAr(QuranData.I.ayahs[g].text).contains(q)) return true;
    for (final id in _chosenTafsirs()) {
      if (_plain['$id:$g']?.contains(q) ?? false) return true;
    }
    return false;
  }

  List<InlineSpan> _spans(String s, Color red) {
    final out = <InlineSpan>[];
    final re = RegExp('[﴿{][^﴾}]{1,400}[﴾}]|\\([^()]{0,60}[\u064B-\u0652][^()]{0,60}\\)');
    var at = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > at) out.add(TextSpan(text: s.substring(at, m.start)));
      out.add(TextSpan(text: s.substring(m.start, m.end), style: TextStyle(color: red)));
      at = m.end;
    }
    if (at < s.length) out.add(TextSpan(text: s.substring(at)));
    return out;
  }

  Future<void> _pick() async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _TafsirChoice());
    if (mounted) {
      setState(() {});
      if (_query.isNotEmpty) _readAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = AppSettings.I.theme;
    final night = th == ReadTheme.night;
    final col = pageColors(th);
    final brown = labelBrown(th);
    final red = quoteRed(th);
    final ids = _chosenTafsirs();
    final svc = TafsirService.I;
    final now = AudioCtl.I.currentG;
    final all = _ayahs();
    final list = _query.isEmpty ? all : [for (final g in all) if (_hit(g)) g];
    final s = _surahNow();
    return Column(children: [
      // the top: its name and the books chosen, the choice of books, and the way out
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 10, 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(tr('التفسير'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text([for (final id in ids) svc.byId(id).name].join('  ·  '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
            ]),
          ),
          GlassCircle(CupertinoIcons.book, size: 40, tip: tr('اختيار التفسير'), onTap: _pick),
          const SizedBox(width: 8),
          GlassCircle(CupertinoIcons.xmark, size: 40, tip: tr('إغلاق'), onTap: widget.onClose),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
        child: SizedBox(
          height: 46,
          child: Glass(
            radius: 23,
            lifted: false,
            child: Center(
              child: TextField(
                controller: _q,
                textInputAction: TextInputAction.search,
                onChanged: (v) {
                  final was = _query.isEmpty;
                  setState(() => _query = v);
                  if (was && v.isNotEmpty) _readAll();
                },
                decoration: InputDecoration(
                  hintText: tr('البحث في التفسير والآيات'),
                  prefixIcon: const Icon(CupertinoIcons.search, size: 19),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 18),
                          onPressed: () {
                            _q.clear();
                            setState(() => _query = '');
                            _followed = null;
                            _follow(jump: true);
                          }),
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        ),
      ),
      Expanded(
        child: s == null
            ? Center(child: Text(tr('شغّل سورة ليظهر تفسيرها هنا'), style: TextStyle(color: softInk(context))))
            : list.isEmpty
                ? Center(child: Text(tr('لا نتائج'), style: TextStyle(color: softInk(context))))
                : NotificationListener<ScrollStartNotification>(
                    onNotification: (n) {
                      if (n.dragDetails != null) _touched = DateTime.now();
                      return false;
                    },
                    child: ScrollablePositionedList.builder(
                      itemScrollController: _items,
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 30),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final g = list[i];
                        final ay = QuranData.I.ayahs[g];
                        final on = g == now;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                            decoration: BoxDecoration(
                              color: col.bg,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: on ? brown.withValues(alpha: 0.75) : brown.withValues(alpha: 0.12), width: on ? 1.6 : 1),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Row(children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                                  child: Text('${tr('الآية')} ${ar(ay.a)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)),
                                ),
                                const Spacer(),
                                InkResponse(
                                  radius: 22,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    _followed = g;
                                    AudioCtl.I.playRange(g, QuranData.I.surahEndG(ay.s), continueAfter: true, reciter: AudioCtl.I.playingReciter);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(on && AudioCtl.I.playing ? CupertinoIcons.speaker_2_fill : CupertinoIcons.play_circle, size: 22, color: brown),
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 6),
                              MushafAyah(g, size: 23, ink: col.text, dark: night),
                              const SizedBox(height: 8),
                              for (final id in ids)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                                  decoration: BoxDecoration(color: cardBeige(th), borderRadius: BorderRadius.circular(20)),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                    Text(svc.byId(id).name, style: TextStyle(color: brown, fontSize: 12.5, fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    FutureBuilder<String>(
                                      future: _text(id, g),
                                      builder: (c, snap) {
                                        if (snap.hasError) {
                                          return Text(tr(svc.byId(id).remote ? 'هذا الكتاب لم يُحمَّل بعد.' : 'تعذّر جلب النص. تحقق من الإنترنت.'),
                                              style: TextStyle(color: col.text.withValues(alpha: 0.6), fontSize: 13.5));
                                        }
                                        if (!snap.hasData) {
                                          return const Align(
                                              alignment: AlignmentDirectional.centerStart,
                                              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)));
                                        }
                                        return Text.rich(TextSpan(children: _spans(snap.data!, red)),
                                            textDirection: svc.byId(id).rtl ? TextDirection.rtl : TextDirection.ltr,
                                            style: TextStyle(fontFamily: 'Tajawal', fontSize: 16, height: 1.85, color: col.text));
                                      },
                                    ),
                                  ]),
                                ),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    ]);
  }
}

/// The choice of the tafsirs shown beside the video: one, two or more, each touch adds or takes away.
class _TafsirChoice extends StatefulWidget {
  const _TafsirChoice();
  @override
  State<_TafsirChoice> createState() => _TafsirChoiceState();
}

class _TafsirChoiceState extends State<_TafsirChoice> {
  late List<String> sel = _chosenTafsirs();

  void _flip(String id) {
    setState(() {
      if (sel.contains(id)) {
        if (sel.length > 1) sel.remove(id);
      } else {
        sel.add(id);
      }
    });
    AppSettings.I.setText('wTafs', sel.join(','));
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final soft = softInk(context);
    final books = TafsirService.I.active.where((t) => t.group == 'tafsir' || !t.remote).toList();
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(tr('اختر تفسيرًا أو أكثر'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(tr('تظهر كلها تحت كل آية بالترتيب الذي تختارها به'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft)),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 0, 14, 16), children: [
              SoftCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var i = 0; i < books.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: 18, endIndent: 18, color: ink.withValues(alpha: 0.08)),
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _flip(books[i].id);
                      },
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 14, 12),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(books[i].name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                              Text(books[i].author, style: TextStyle(fontSize: 12.5, color: soft)),
                            ]),
                          ),
                          if (sel.contains(books[i].id))
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: brownOf(context)),
                              child: Center(
                                child: Text(ar(sel.indexOf(books[i].id) + 1), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                              ),
                            )
                          else
                            Icon(CupertinoIcons.circle, size: 24, color: soft.withValues(alpha: 0.6)),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// «تفسير» in a sheet under the video on the page: the video stays above it, showing.
Future<void> showStageTafsir(BuildContext context, {required double top}) {
  final h = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.05),
    builder: (c) => SizedBox(
      height: (h - top - 10).clamp(320.0, h * 0.92),
      child: StageTafsirPanel(onClose: () => Navigator.of(c).maybePop()),
    ),
  );
}
