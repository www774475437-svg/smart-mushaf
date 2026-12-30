import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'page_route.dart';
import '../services/settings.dart';
import 'glass_sheet.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'kutub.dart';

/// «كيف تضيف درّة»: a short film of the app itself (a book opened, a line marked, the quote published),
/// with the same steps written under it. A card at the head of «درر» offers it until the reader puts
/// the card away; after that it is found in the page's own menu.
class DurarHow {
  static const film = 'assets/durar/how.mp4';

  /// The card is put away (true until the phone's own word has been read, so it never flashes).
  static final ValueNotifier<bool> off = ValueNotifier<bool>(true);
  static bool _read = false;

  static Future<void> load() async {
    if (_read) return;
    _read = true;
    try {
      off.value = (await SharedPreferences.getInstance()).getBool('durarHowOff') ?? false;
    } catch (_) {
      off.value = false;
    }
  }

  static Future<void> close() async {
    off.value = true;
    try {
      (await SharedPreferences.getInstance()).setBool('durarHowOff', true);
    } catch (_) {}
  }

  static void open(BuildContext c) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const DurarHowScreen()));

  static const steps = [
    'افتح كتابًا من «كتب أهل العلم».',
    'ظلّل النص الذي استوقفك: اضغط عليه مطوّلًا ثم اسحب.',
    'اضغط «خيارات الكتاب» في أعلى الصفحة، ثم «انشر ما حدّدته في «درر»»، ثم «انشر».',
  ];

  /// The other way in, said under the steps.
  static const also = 'وفي تفسير أي آية من المصحف تجد زر «انشرها في «درر»» تحت التفسير.';
}

/// The three steps, numbered.
class _Steps extends StatelessWidget {
  const _Steps();
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Column(children: [
      for (var i = 0; i < DurarHow.steps.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Text(ar(i + 1), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown, height: 1.1)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(tr(DurarHow.steps[i]), style: const TextStyle(fontSize: 14.5, height: 1.75, fontWeight: FontWeight.w600))),
          ]),
        ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(36, 4, 0, 0),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr(DurarHow.also), style: TextStyle(fontSize: 12.5, height: 1.75, color: softInk(context)))),
      ),
    ]);
  }
}

/// At the head of «درر»: the offer of the film, with a cross that puts it away.
class DurarHowCard extends StatelessWidget {
  const DurarHowCard({super.key});
  @override
  Widget build(BuildContext context) {
    DurarHow.load();
    final brown = brownOf(context);
    final soft = softInk(context);
    return ValueListenableBuilder<bool>(
      valueListenable: DurarHow.off,
      builder: (context, off, _) => off
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
              child: SoftCard(
                radius: 22,
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
                onTap: () => DurarHow.open(context),
                child: Row(children: [
                  TintSquare(Sf.play_arrow_rounded, brown, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('كيف تضيف درّة؟'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
                      Text(tr('شرح قصير من داخل التطبيق'), style: TextStyle(fontSize: 12.5, color: soft)),
                    ]),
                  ),
                  IconButton(tooltip: tr('إغلاق'), onPressed: DurarHow.close, icon: Icon(Sf.close_rounded, size: 19, color: soft)),
                ]),
              ),
            ),
    );
  }
}

/// The film and its steps.
class DurarHowScreen extends StatefulWidget {
  const DurarHowScreen({super.key});
  @override
  State<DurarHowScreen> createState() => _DurarHowScreenState();
}

class _DurarHowScreenState extends State<DurarHowScreen> {
  VideoPlayerController? _c;
  bool _ready = false, _bad = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final c = VideoPlayerController.asset(DurarHow.film, videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
      _c = c;
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      if (!mounted) return;
      setState(() => _ready = true);
      await c.play();
    } catch (_) {
      // the film could not be shown on this phone: the written steps stand alone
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
    final cs = Theme.of(context).colorScheme;
    final high = MediaQuery.sizeOf(context).height * 0.56;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('كيف تضيف درّة'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(18, 10, 18, 24)), children: [
        if (!_bad)
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: high),
              child: AspectRatio(
                aspectRatio: _ready && c != null && c.value.aspectRatio > 0 ? c.value.aspectRatio : 9 / 19.5,
                child: GestureDetector(
                  onTap: () {
                    if (!_ready || c == null) return;
                    c.value.isPlaying ? c.pause() : c.play();
                    setState(() {});
                  },
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 24, offset: const Offset(0, 10))],
                    ),
                    child: _ready && c != null
                        ? Stack(fit: StackFit.expand, children: [
                            VideoPlayer(c),
                            if (!c.value.isPlaying) Center(child: Icon(Sf.play_circle_fill_rounded, size: 58, color: Colors.white.withValues(alpha: 0.92))),
                          ])
                        : const Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4))),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 18),
        const _Steps(),
        const SizedBox(height: 16),
        SoftButton(
          label: tr('افتح كتب أهل العلم'),
          icon: Sf.menu_book_outlined,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KutubScreen())),
        ),
      ]),
    );
  }
}

/// «أضف درّة», always at hand on the page of «درر»: it says how, and leads to the books.
class AddDurraPill extends StatelessWidget {
  const AddDurraPill({super.key});
  @override
  Widget build(BuildContext context) {
    final on = isDark(context) ? Colors.black : Colors.white;
    return Pulse(
      low: 0.94,
      child: Material(
        color: brownOf(context),
        elevation: 6,
        shadowColor: Colors.black45,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showAddDurra(context),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 16, 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Sf.add_rounded, size: 19, color: on),
              const SizedBox(width: 5),
              Text(tr('أضف درّة'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: on)),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<void> showAddDurra(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('أضف درّة'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.6)),
            Text(tr('الدرّة نصٌّ استوقفك في كتاب أو تفسير، تنشره بلفظه ومصدره.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.7, color: softInk(ctx))),
            const SizedBox(height: 10),
            const _Steps(),
            const SizedBox(height: 14),
            SoftButton(
              label: tr('افتح كتب أهل العلم'),
              icon: Sf.menu_book_outlined,
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KutubScreen()));
              },
            ),
            const SizedBox(height: 10),
            SoftButton(
              label: tr('شاهد الشرح'),
              icon: Sf.play_arrow_rounded,
              soft: true,
              height: 46,
              onTap: () {
                Navigator.pop(ctx);
                DurarHow.open(context);
              },
            ),
          ]),
        ),
      ),
    );
