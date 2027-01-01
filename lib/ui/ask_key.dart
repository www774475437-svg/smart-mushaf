import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/ask.dart';
import '../services/ask_key.dart';
import '../services/tr.dart';
import 'ask.dart' show kAskTone;
import 'common.dart';

/// The mark of speaking with the assistant: five upright lines of a voice, drawn by the app itself.
class VoiceLines extends StatelessWidget {
  final double size;
  final Color color;
  const VoiceLines({super.key, this.size = 22, required this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _LinesPaint(color));
}

class _LinesPaint extends CustomPainter {
  final Color color;
  const _LinesPaint(this.color);
  static const _tall = [0.34, 0.68, 1.0, 0.56, 0.30];
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width / 9.4;
    final gap = (s.width - w * _tall.length) / (_tall.length - 1);
    final p = Paint()..color = color;
    for (var i = 0; i < _tall.length; i++) {
      final h = s.height * 0.86 * _tall[i];
      final x = i * (w + gap);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, (s.height - h) / 2, w, h), Radius.circular(w / 2)), p);
    }
  }

  @override
  bool shouldRepaint(_LinesPaint old) => old.color != color;
}

/// «مفتاحك من Google»: what the reader's own key is, how it is made, and where it is put in.
///
/// The one who opens it reads first what it is for and what comes with it, then makes the key at
/// Google in three steps and pastes it here. It is asked of Google once, and kept only if Google
/// knows it. Once a key is in, this page shows that it is, and how it is stopped (at Google).
class AskKeyScreen extends StatefulWidget {
  const AskKeyScreen({super.key});
  @override
  State<AskKeyScreen> createState() => _AskKeyScreenState();
}

class _AskKeyScreenState extends State<AskKeyScreen> with WidgetsBindingObserver {
  final _c = TextEditingController();
  bool _busy = false, _typing = false, _went = false, _back = false, _more = false;
  String _err = '';

  @override
  void initState() {
    super.initState();
    AskKey.I.load();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    // he has read that the key before this one stopped
    AskKey.I.sawLost();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // back from Google's page: the step of pasting is the one lit
    if (state == AppLifecycleState.resumed && _went && mounted) setState(() => _back = true);
  }

  Future<void> _open() async {
    HapticFeedback.selectionClick();
    _went = true;
    try {
      await launchUrl(Uri.parse(AskKey.page), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر فتح الصفحة. افتح aistudio.google.com من المتصفح.'));
    }
  }

  Future<void> _paste() async {
    HapticFeedback.selectionClick();
    String? t;
    try {
      t = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {}
    await _take(t ?? '', pasted: true);
  }

  Future<void> _take(String raw, {bool pasted = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = '';
    });
    final r = await AskKey.I.take(raw);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = r;
    });
    if (r.isNotEmpty) return;
    _c.clear();
    // the key is in its place: it is not left where anything pasted next would show it
    if (pasted) Clipboard.setData(const ClipboardData(text: ''));
    HapticFeedback.mediumImpact();
    toast(context, tr('تم التفعيل. أسئلتك الآن على مفتاحك.'));
  }

  String _why(String r) => switch (r) {
        'shape' => tr('الذي نسختَه ليس مفتاحًا. انسخ المفتاح من صفحته عند Google ثم اضغط «الصق المفتاح».'),
        'key' => tr('Google لم تقبل هذا المفتاح. انسخه كاملًا من صفحته ثم أعد.'),
        'region' => tr('Google لا تتيح حصتها المجانية في بلدك الآن.'),
        _ => tr('تعذّر الوصول إلى Google. تأكد من الإنترنت ثم أعد.'),
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AskKey.I, AskStore.I]),
      builder: (context, _) {
        final k = AskKey.I;
        final cs = Theme.of(context).colorScheme;
        final dark = isDark(context);
        final soft = cs.onSurface.withValues(alpha: 0.64);
        final tone = dark ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
        final video = AskStore.I.keyVideo;
        return Scaffold(
          appBar: GlassAppBar(title: Text(tr('مفتاحك من Google'))),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 40 + MediaQuery.paddingOf(context).bottom),
            children: [
              // what it is for, in a few lines, before anything is asked of him
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: kAskTone.withValues(alpha: dark ? 0.30 : 0.13), borderRadius: BorderRadius.circular(14)),
                      alignment: Alignment.center,
                      child: Icon(k.on ? Sf.check_circle_rounded : Sf.speed_rounded, color: tone, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(tr(k.on ? 'مفتاحك مفعّل' : 'أسئلة أكثر بمفتاحك'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.25)),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Text(
                    tr(k.on
                        ? 'أسئلتك في «اسأل تبيان» الآن على حصتك أنت عند Google: النموذج الأقوى أولًا، فإذا انتهت حصته فالذي بعده، ثم الذي بعده.'
                        : 'ضع مفتاحك المجاني من Google، فتصير أسئلتك على حصتك أنت: أسئلة أكثر في اليوم، وبالنموذج الأقوى أولًا.'),
                    style: TextStyle(fontSize: 15.5, height: 1.7, color: cs.onSurface.withValues(alpha: 0.86)),
                  ),
                ]),
              ),
              if (k.lost && !k.on)
                _Word(icon: Sf.info_outline_rounded, tone: tone, text: tr('مفتاحك السابق لم يعد يعمل عند Google، فرجع التطبيق بك إلى أسئلته المعتادة. تستطيع أن تضع مفتاحًا جديدًا.')),
              if (!k.on)
                GroupCard(title: tr('الطريقة'), children: [
                  _Step(
                    n: 1,
                    tone: tone,
                    title: tr('افتح صفحة المفتاح عند Google'),
                    line: '',
                    child: SoftButton(label: tr('افتح صفحة المفتاح'), icon: Sf.language_rounded, soft: _back, height: 44, onTap: _open),
                  ),
                  _Step(
                    n: 2,
                    tone: tone,
                    title: tr('أنشئ المفتاح وانسخه'),
                    line: tr('اضغط هناك «Create API key» (إنشاء مفتاح)، ثم «Copy» (نسخ).'),
                  ),
                  _Step(
                    n: 3,
                    tone: tone,
                    title: tr('ارجع إلى هنا والصقه'),
                    line: '',
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_busy)
                        const SizedBox(height: 48, child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))))
                      else
                        SoftButton(label: tr('الصق المفتاح'), icon: Sf.paste_rounded, soft: !_back, height: 44, onTap: _paste),
                      if (_err.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(_why(_err), style: const TextStyle(fontSize: 13.5, height: 1.6, fontWeight: FontWeight.w600, color: Color(0xFFD8452F))),
                        ),
                      if (!_typing)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: _busy ? null : () => setState(() => _typing = true),
                            child: Text(tr('أو اكتبه بيدك'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: tone)),
                          ),
                        )
                      else ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _c,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(hintText: tr('المفتاح'), isDense: true),
                          onSubmitted: (v) => _take(v),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(onPressed: _busy ? null : () => _take(_c.text), child: Text(tr('فعّل'), style: TextStyle(fontWeight: FontWeight.w800, color: tone))),
                        ),
                      ],
                    ]),
                  ),
                ]),
              GroupCard(title: tr(k.on ? 'للعلم' : 'اعرف قبل أن تفعّله'), children: [
                _Note(Sf.lock_rounded, tone, tr('المفتاح يبقى في هاتفك. يذهب مع سؤالك إلى Google وحدها، ولا يصل إلينا، ولا يُسأل به لغيرك.')),
                _Note(Sf.visibility_rounded, tone, tr('في الحصة المجانية قد تستعمل Google ما تكتبه وأجوبته لتحسين خدماتها، وقد يقرؤه مراجعون عندها. فلا تكتب في سؤالك شيئًا خاصًّا.')),
                _Note(Sf.person_rounded, tone, tr('Google تشترط أن يكون صاحب المفتاح قد بلغ 18 سنة.')),
                if (_more) ...[
                  _Note(Sf.info_outline_rounded, tone, tr('الأجوبة كما هي: معاني الآيات تُنقل من كتب التفسير، والمساعد لا يفسّر من عنده ولا يفتي.')),
                  _Note(Sf.speed_rounded, tone, tr('عدد الأسئلة في اليوم تحدده Google وقد تغيّره، وتراه في صفحة مفتاحك عندها.')),
                  _Note(Sf.schedule_rounded, tone, tr('إذا انتهت حصة مفتاحك في يوم، انتظرت أسئلتك إلى الغد. أسئلة التطبيق المعتادة لا ترجع ما دام مفتاحك هنا.')),
                  _Note(Sf.link_rounded, tone, tr('لإيقاف مفتاحك: احذفه من صفحته عند Google، فيرجع التطبيق بك إلى أسئلته المعتادة.')),
                ] else
                  InkWell(
                    onTap: () => setState(() => _more = true),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
                      child: Row(children: [
                        Expanded(child: Text(tr('المزيد عن المفتاح'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tone))),
                        Icon(Sf.keyboard_arrow_down_rounded, size: 20, color: tone),
                      ]),
                    ),
                  ),
              ]),
              if (k.on)
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 2, 2, 12),
                  child: SoftButton(label: tr('افتح صفحة المفتاح'), icon: Sf.language_rounded, soft: true, height: 48, onTap: _open),
                ),
              GroupCard(title: tr('الاتصال الصوتي'), children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(children: [
                    VoiceLines(size: 24, color: tone),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('تحدّث مع المساعد بصوتك'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(tr('قريبًا إن شاء الله، ويعمل بهذا المفتاح نفسه.'), style: TextStyle(fontSize: 13, height: 1.5, color: soft)),
                      ]),
                    ),
                  ]),
                ),
              ]),
              if (video.startsWith('https://'))
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
                  child: SoftButton(
                    label: tr('شاهد الشرح'),
                    icon: Sf.play_circle_fill_rounded,
                    soft: true,
                    height: 48,
                    onTap: () => launchUrl(Uri.parse(video), mode: LaunchMode.externalApplication),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One step of the way, under its number.
class _Step extends StatelessWidget {
  final int n;
  final Color tone;
  final String title, line;
  final Widget? child;
  const _Step({required this.n, required this.tone, required this.title, required this.line, this.child});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: tone.withValues(alpha: 0.16), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(ar(n), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: tone, height: 1.1)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4))),
            if (line.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(line, style: TextStyle(fontSize: 13.5, height: 1.6, color: cs.onSurface.withValues(alpha: 0.64))),
            ],
            if (child != null) ...[const SizedBox(height: 10), child!],
          ]),
        ),
      ]),
    );
  }
}

/// One thing to know, beside its small mark.
class _Note extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String text;
  const _Note(this.icon, this.tone, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: Icon(icon, size: 18, color: tone)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(fontSize: 14.5, height: 1.65, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.86)))),
        ]),
      );
}

/// A word of the app's own at the head of the page.
class _Word extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String text;
  const _Word({required this.icon, required this.tone, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(2, 0, 2, 14),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 19, color: tone)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.6, fontWeight: FontWeight.w600))),
        ]),
      );
}

/// The slim line over the place of writing when the day's questions are spent: the way to more.
class OwnOffer extends StatelessWidget {
  final VoidCallback onTap;
  const OwnOffer({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final tone = dark ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
    return Material(
      color: kAskTone.withValues(alpha: dark ? 0.26 : 0.11),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 10, 11),
          child: Row(children: [
            Icon(Sf.speed_rounded, size: 19, color: tone),
            const SizedBox(width: 10),
            Expanded(
              child: Text(tr('انتهت أسئلة اليوم. زِد أسئلتك بمفتاحك من Google، مجانًا.'), style: const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w700)),
            ),
            Icon(Directionality.of(context) == TextDirection.rtl ? Sf.chevron_left_rounded : Sf.chevron_right_rounded, size: 20, color: tone),
          ]),
        ),
      ),
    );
  }
}
