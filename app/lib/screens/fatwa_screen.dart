import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../data/api.dart';
import '../services/auth.dart';
import '../services/prefs.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../ui/sf.dart';
import '../widgets/fatwa.dart';
import 'ask_screen.dart';
import 'lists.dart';
import 'panel_screen.dart';

void openFatwa(BuildContext c, int id) => pushPage(c, FatwaScreen(id));

String fatwaText(Json f) => [
      '${f['title']}',
      if ('${f['question']}'.isNotEmpty) 'السؤال:\n${f['question']}',
      if ('${f['summary'] ?? ''}'.isNotEmpty) 'خلاصة الجواب:\n${f['summary']}',
      'الجواب:\n${f['answer']}',
      'أجاب عنها: ${sheikhOf(f)}\nرقم الفتوى: ${f['id']}\n${link(f['id'] as int)}',
    ].join('\n\n');

class FatwaScreen extends StatefulWidget {
  final int id;
  const FatwaScreen(this.id, {super.key});
  @override
  State<FatwaScreen> createState() => _FatwaScreenState();
}

class _FatwaScreenState extends State<FatwaScreen> {
  Timer? _t;
  bool? _voted;
  @override
  void initState() {
    super.initState();
    Prefs.I.read(widget.id);
    _t = Timer(const Duration(seconds: 4), () => Api.I.ping('/fatwa/${widget.id}/view'));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _vote(bool yes) {
    setState(() => _voted = yes);
    Api.I.ping('/fatwa/${widget.id}/vote', {'yes': yes});
  }

  Future<void> _report() async {
    final t = await askText(context, 'ما الخطأ الذي وجدته؟', hint: 'اكتبه مختصرًا', lines: 5);
    if (t == null || t.length < 4 || !mounted) return;
    try {
      await Api.I.post('/fatwa/${widget.id}/report', {'text': t});
      if (mounted) toast(context, 'وصلت ملاحظتك إلى المشرفين');
    } catch (e) {
      if (mounted) toast(context, '$e', bad: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([Prefs.I, Auth.I]),
      builder: (context, _) => Scaffold(
            appBar: AppBar(title: Text('الفتوى ${widget.id}'), actions: [
              TopAction(Auth.I.saves.contains(widget.id) ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, tip: 'حفظ', onTap: () async {
                final on = await Auth.I.toggleSave(widget.id);
                if (context.mounted) toast(context, on ? 'حُفظت في «المحفوظات»' : 'أُزيلت من المحفوظات');
              }),
              const SizedBox(width: 10),
            ]),
            body: Loaded(kept: () => Api.I.kept('/fatwa/${widget.id}'), load: () => Api.I.open('/fatwa/${widget.id}'), builder: (context, f, reload) => _page(context, f)),
          ));

  Widget _page(BuildContext context, Json f) {
    final dark = isDark(context), m = Pal.muted(context), refs = {for (final r in rows(f['refs'])) r['id'] as int}, d = f['dates'] as Map? ?? const {}, size = Prefs.I.size;
    Widget fact(String k, String v) => Expanded(
            child: Column(children: [
          Text(k, style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: m)),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700))),
        ]));
    Widget part(String title, Color c, String text, {Color? face, Widget? top}) => Container(
          width: double.infinity,
          color: face,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(10)),
                child: Text(title, style: TextStyle(fontFamily: kUiFont, fontSize: 15, height: 1.6, fontWeight: FontWeight.w700, color: dark ? Colors.black : Colors.white))),
            const SizedBox(height: 12),
            if (top != null) ...[top, const SizedBox(height: 12)],
            RichAnswer(text, size: size, refs: refs, onRef: (n) => openFatwa(context, n)),
          ]),
        );
    Widget act(IconData i, String t, VoidCallback f) => Expanded(
        child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(children: [Icon(i, size: 21, color: inkOf(context)), const SizedBox(height: 4), Text(t, style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: m))]))));
    Widget group(String t, List<Json> l) => l.isEmpty ? const SizedBox.shrink() : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Heading(t), for (final x in l) _Row(x, () => openFatwa(context, x['id'] as int))]);
    final path = [if ('${f['parent_name'] ?? ''}'.isNotEmpty) ('${f['parent']}', '${f['parent_name']}'), ('${f['chapter']}', '${f['chapter_name'] ?? 'متفرقات'}')];
    return ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 30), children: [
      if (f['kept'] == true) Padding(padding: const EdgeInsets.fromLTRB(22, 4, 22, 0), child: Text('أنت بلا إنترنت، وهذه النسخة المحفوظة في جهازك.', style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: m))),
      Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final (i, (id, n)) in path.indexed) ...[
              if (i > 0) Icon(CupertinoIcons.chevron_left, size: 13, color: m),
              TextButton(style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 38)), onPressed: () => pushPage(context, ListScreen(title: n, query: {'chapter': id})), child: Text(n, style: const TextStyle(fontSize: 14))),
            ]
          ])),
      SoftCard(
        margin: const EdgeInsets.symmetric(horizontal: 14),
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 20, 18, 14), child: SelectableText('${f['title']}', style: const TextStyle(fontFamily: kUiFont, fontSize: 21, fontWeight: FontWeight.w700, height: 1.5))),
          InkWell(
              onTap: () => pushPage(context, SheikhScreen(id: f['sheikh_id'] as int)),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                  child: Row(children: [
                    NameCircle('${f['sheikh']}', size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('أجاب عنها', style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: m)),
                      Text(sheikhOf(f), style: const TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, height: 1.5)),
                    ])),
                    Icon(CupertinoIcons.chevron_left, size: 17, color: m),
                  ]))),
          Container(
              margin: const EdgeInsets.symmetric(horizontal: 14),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: Pal.bg(context), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [fact('رقم الفتوى', '${f['id']}'), fact('التاريخ', '${d['h'] ?? ''}'), fact('القراءات', '${f['views']}')])),
          Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Row(children: [
                act(CupertinoIcons.share, 'مشاركة', () => _share(context, f)),
                act(CupertinoIcons.doc_on_doc, 'نسخ', () {
                  Clipboard.setData(ClipboardData(text: fatwaText(f)));
                  toast(context, 'نُسخت الفتوى مع رقمها ورابطها');
                }),
                act(CupertinoIcons.textformat_size, 'الخط', () => showModalBottomSheet<void>(context: context, builder: (_) => const FontSheet())),
                if (Auth.I.staff && (Auth.I.role != 'sheikh' || Auth.I.sheikh == f['sheikh_id'])) act(CupertinoIcons.pencil, 'تعديل', () => pushPage(context, FatwaEditor(id: f['id'] as int))) else act(CupertinoIcons.flag, 'بلاغ', _report),
              ])),
          if ('${f['question']}'.isNotEmpty) part('السؤال', dark ? const Color(0xFFF0A878) : kAsk, '${f['question']}', face: dark ? const Color(0xFF2A211B) : const Color(0xFFFBF1EA)),
          if ('${f['summary'] ?? ''}'.isNotEmpty) part('خلاصة الجواب', Pal.accent(context), '${f['summary']}', face: Pal.accent(context).withValues(alpha: .07)),
          part('الجواب', Pal.accent(context), '${f['answer']}', top: '${f['audio'] ?? ''}'.startsWith('https://') ? AudioBar(url: '${f['audio']}', title: '${f['title']}', by: sheikhOf(f)) : null),
          Container(height: .7, color: Pal.line(context)),
          Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 10, 10),
              child: _voted != null
                  ? const SizedBox(height: 48, child: Align(alignment: AlignmentDirectional.centerStart, child: Text('جزاك الله خيرًا، وصلنا رأيك.')))
                  : Row(children: [const Expanded(child: Text('هل أفادك الجواب؟')), TextButton(onPressed: () => _vote(true), child: const Text('نعم')), TextButton(onPressed: () => _vote(false), child: const Text('لا'))])),
        ]),
      ),
      group('فتاوى أحال إليها الجواب', rows(f['refs'])),
      group('فتاوى أحالت إلى هذه الفتوى', rows(f['back'])),
      group('فتاوى ذات صلة', rows(f['related'])),
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 26, 16, 0),
          child: SoftCard(
              tint: kAsk,
              child: Column(children: [
                const Text('لم تجد جواب مسألتك؟', style: TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                SoftButton(label: 'اسأل الشيخ', icon: CupertinoIcons.chat_bubble_text, onTap: () => pushPage(context, const AskScreen())),
              ]))),
    ]);
  }

  void _share(BuildContext context, Json f) {
    final box = context.findRenderObject() as RenderBox?;
    SharePlus.instance.share(ShareParams(text: '${f['title']}\n${link(f['id'] as int)}', sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & const Size(60, 60)));
  }
}

class _Row extends StatelessWidget {
  final Json f;
  final VoidCallback onTap;
  const _Row(this.f, this.onTap);
  @override
  Widget build(BuildContext context) => SoftCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      radius: 20,
      onTap: onTap,
      child: Row(children: [NumTag(f['id']), const SizedBox(width: 11), Expanded(child: Text('${f['title']}', style: const TextStyle(fontFamily: kUiFont, fontSize: 15.5, height: 1.55, fontWeight: FontWeight.w500)))]));
}

class FontSheet extends StatelessWidget {
  const FontSheet({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Prefs.I,
      builder: (context, _) => SafeArea(
              child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('حجم خط الفتوى', style: TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text('الحمد لله رب العالمين', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Amiri', fontSize: Prefs.I.size, height: 1.9)),
              Slider.adaptive(value: Prefs.I.size, min: 16, max: 34, divisions: 9, label: '${Prefs.I.size.round()}', onChanged: Prefs.I.setSize),
            ]),
          )));
}

/// مشغل الصوتية تحت عنوان الجواب، ويبقى يعمل والشاشة مغلقة.
class AudioBar extends StatefulWidget {
  final String url, title, by;
  const AudioBar({super.key, required this.url, required this.title, required this.by});
  @override
  State<AudioBar> createState() => _AudioBarState();
}

class _AudioBarState extends State<AudioBar> {
  final _p = AudioPlayer();
  bool _set = false, _busy = false;
  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_p.playing) return _p.pause();
    try {
      if (!_set) {
        setState(() => _busy = true);
        await _p.setAudioSource(AudioSource.uri(Uri.parse(widget.url), tag: MediaItem(id: widget.url, title: widget.title, artist: widget.by, album: AppConfig.name)));
        _set = true;
      }
      if (_p.processingState == ProcessingState.completed) await _p.seek(Duration.zero);
      unawaited(_p.play());
    } catch (_) {
      if (mounted) toast(context, 'تعذّر تشغيل الصوتية، تأكد من اتصال الشبكة', bad: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  static String _f(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Pal.bg(context), borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: StreamBuilder<PlayerState>(
          stream: _p.playerStateStream,
          builder: (context, s) => StreamBuilder<Duration>(
            stream: _p.positionStream,
            builder: (context, p) {
              final total = _p.duration ?? Duration.zero, at = p.data ?? Duration.zero, on = (s.data?.playing ?? false) && s.data?.processingState != ProcessingState.completed;
              return Row(children: [
                IconButton(onPressed: _busy ? null : _toggle, tooltip: on ? 'إيقاف' : 'استماع', icon: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(on ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill)),
                Expanded(child: Slider.adaptive(value: total == Duration.zero ? 0 : (at.inMilliseconds / total.inMilliseconds).clamp(0, 1), onChanged: total == Duration.zero ? null : (v) => _p.seek(total * v))),
                Text(total == Duration.zero ? 'استماع' : _f(total - at), style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: Pal.muted(context))),
                const SizedBox(width: 8),
              ]);
            },
          ),
        ),
      );
}
