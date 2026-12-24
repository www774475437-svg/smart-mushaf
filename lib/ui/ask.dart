import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/ask.dart';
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
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(title: tr('نسخة تجريبية'), onClose: () => Navigator.pop(c)),
          for (final (icon, text) in [
            (Sf.info_outline_rounded, 'مساعد تبيان في أول أمره: قد يخطئ في الجواب أو في مكان شيء من التطبيق.'),
            (Sf.menu_book_rounded, 'يجيب من دليل التطبيق ومن كتبه، ويذكر الآية بموضعها والتطبيق يعرضها من مصحفه.'),
            (Sf.school_rounded, 'هو للإرشاد والتيسير، لا للفتوى: في الأحكام ومسائل الخلاف ارجع إلى أهل العلم.'),
            (Sf.person_outline_rounded, 'اسمك ومحادثاتك تبقى في هاتفك وحده، وتجدها في «محادثاتي»، وتمحو منها ما شئت.'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TintSquare(icon, kAskTone, size: 34),
                const SizedBox(width: 12),
                Expanded(child: Text(tr(text), style: const TextStyle(fontSize: 14.5, height: 1.75))),
              ]),
            ),
          const SizedBox(height: 8),
          SoftButton(label: tr('فهمت'), height: 48, onTap: () => Navigator.pop(c)),
        ]),
      ),
    ),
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
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: SoftCard(
              tint: kAskTone,
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              onTap: open,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const TintSquare(Sf.question_answer_rounded, kAskTone, size: 42, full: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(tr('اسأل تبيان'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.4))),
                        const SizedBox(width: 8),
                        const AskTrialChip(),
                      ]),
                      Text(tr('يدلّك على ما في التطبيق، ويجيبك من كتبه'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Container(
                  height: 46,
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 6, 0),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface.withValues(alpha: isDark(context) ? 0.4 : 0.85),
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(color: kAskTone.withValues(alpha: 0.18)),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(a.name.isEmpty ? tr('اكتب سؤالك…') : '${tr('بماذا أعينك يا')} ${a.name}؟', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: softInk(context)))),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(color: kAskTone, shape: BoxShape.circle),
                      child: const Icon(Sf.arrow_upward_rounded, color: Colors.white, size: 19),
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

class _AskScreenState extends State<AskScreen> {
  final _c = TextEditingController();
  final _focus = FocusNode();
  AskStore get a => AskStore.I;
  late int? _g = widget.g;

  @override
  void initState() {
    super.initState();
    a.load().then((_) {
      if (!mounted) return;
      a.welcome();
      final f = widget.first;
      if (f != null && f.trim().isNotEmpty) _send(f);
    });
  }

  @override
  void dispose() {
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

  /// «محادثاتي»: his talks kept on the phone, the newest first; a press goes back to one.
  void _talks() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: a,
        builder: (ctx, _) {
          final l = a.past;
          final soft = softInk(ctx);
          return SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SheetHeader(title: tr('محادثاتي'), sub: l.isEmpty ? null : tr('تبقى في هاتفك وحده')),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: SoftButton(
                  label: tr('محادثة جديدة'),
                  icon: Sf.edit_note_rounded,
                  height: 48,
                  onTap: () {
                    Navigator.pop(ctx);
                    _new();
                  },
                ),
              ),
              if (l.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 30),
                  child: Text(tr('لا محادثات بعد. اسأل سؤالك الأول، ويبقى هنا لتعود إليه.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, color: soft)),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                    itemCount: l.length,
                    itemBuilder: (ctx, i) {
                      final t = l[i];
                      final on = t.id == a.curId;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Material(
                          color: on ? kAskTone.withValues(alpha: isDark(ctx) ? 0.26 : 0.11) : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () {
                              Navigator.pop(ctx);
                              a.openTalk(t.id);
                            },
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 4, 9),
                              child: Row(children: [
                                Icon(Sf.question_answer_rounded, size: 20, color: on ? kAskTone : soft),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w800 : FontWeight.w600, height: 1.5)),
                                    Text(tr(agoText(t.at)), style: TextStyle(fontSize: 12, color: soft)),
                                  ]),
                                ),
                                IconButton(
                                  tooltip: tr('حذف'),
                                  icon: Icon(Sf.delete_outline_rounded, size: 20, color: soft),
                                  onPressed: () async {
                                    if (!await askSure(ctx, 'حذف هذه المحادثة؟', body: 'تُمحى من هاتفك ولا تعود.', ok: 'احذف')) return;
                                    a.removeTalk(t.id);
                                    if (a.msgs.isEmpty) a.welcome();
                                  },
                                ),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }

  /// The face of a talk before its first question, as in the great assistants: a greeting in the
  /// middle of the page, and a few questions to begin with under it.
  Widget _hero(BuildContext context) {
    final soft = softInk(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const TintSquare(Sf.question_answer_rounded, kAskTone, size: 60),
          const SizedBox(height: 16),
          Text(a.name.isEmpty ? tr('السلام عليكم ورحمة الله') : '${tr('السلام عليكم يا')} ${a.name}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.5)),
          const SizedBox(height: 4),
          Text(tr(a.name.isEmpty ? 'أنا مساعد تبيان: أدلّك على ما في التطبيق، وأجيبك من كتبه. بماذا أناديك؟' : 'بماذا أعينك اليوم؟'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.7, color: soft)),
          const SizedBox(height: 20),
          for (final s in _starts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SoftCard(
                radius: 18,
                padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 10, 11),
                onTap: () => _send(tr(s.$2)),
                child: Row(children: [
                  Icon(s.$1, size: 20, color: kAskTone),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr(s.$2), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.5))),
                  FwdIcon(size: 18, color: soft),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return ListenableBuilder(
      listenable: Listenable.merge([a, Cloud.I]),
      builder: (context, _) {
        final l = a.msgs;
        final ay = _g == null ? null : QuranData.I.ayahs[_g!];
        // nothing asked yet: the greeting stands in the middle instead of a lone line at the foot
        final fresh = !a.busy && !l.any((m) => m.mine);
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
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  itemCount: l.length + (a.busy ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (a.busy && i == 0) return const Align(alignment: AlignmentDirectional.centerEnd, child: _Typing());
                    final m = l[l.length - 1 - (i - (a.busy ? 1 : 0))];
                    return _Bubble(m);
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
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Glass(
                  radius: 26,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 6, 2),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(
                        child: TextField(
                          controller: _c,
                          focusNode: _focus,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: 900,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: tr('اكتب سؤالك…'),
                            counterText: '',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Material(
                          color: a.busy ? kAskTone.withValues(alpha: 0.4) : kAskTone,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: a.busy ? null : _send,
                            child: const SizedBox(width: 38, height: 38, child: Icon(Sf.arrow_upward_rounded, color: Colors.white, size: 21)),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                    a.left == null ? tr('مساعد تجريبي، وقد يخطئ. راجع أهل العلم في الأحكام.') : '${tr('بقي لك اليوم')} ${ar(a.left!)} • ${tr('مساعد تجريبي، وقد يخطئ')}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: soft)),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// One line of the talk: his own at the start side in the assistant's colour; the assistant's on the
/// page's face, with its ayahs shown from the mushaf and the ways to copy and share under it.
class _Bubble extends StatelessWidget {
  final AskMsg m;
  const _Bubble(this.m);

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
    final gs = m.mine ? const <int>[] : _ayahs();
    final plain = m.text.replaceAllMapped(_ref, (x) {
      final s = int.parse(x.group(1)!);
      return s >= 1 && s <= 114 ? '(${surahName(s)}: ${x.group(2)})' : '';
    }).replaceAll('**', '');
    return Align(
      alignment: m.mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * (m.mine ? 0.80 : 0.90)),
        margin: const EdgeInsets.symmetric(vertical: 5),
        child: Column(crossAxisAlignment: m.mine ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
            decoration: BoxDecoration(
              color: m.mine ? kAskTone.withValues(alpha: dark ? 0.34 : 0.14) : cs.surface,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(20),
                topEnd: const Radius.circular(20),
                bottomStart: Radius.circular(m.mine ? 6 : 20),
                bottomEnd: Radius.circular(m.mine ? 20 : 6),
              ),
              boxShadow: m.mine ? null : [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.2 : 0.04), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              _AskText(m.text),
              for (final g in gs.take(3))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Material(
                    color: kAskTone.withValues(alpha: dark ? 0.18 : 0.07),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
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
            ]),
          ),
          if (!m.mine && !m.own)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 2, end: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _Small(Sf.copy_rounded, tr('نسخ'), () {
                  Clipboard.setData(ClipboardData(text: plain));
                  toast(context, tr('نُسخ الجواب'));
                }),
                _Small(Sf.ios_share_rounded, tr('مشاركة'), () => Share.share('$plain\n\n— ${tr('مساعد تبيان (تجريبي)')}')),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Small extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _Small(this.icon, this.tip, this.onTap);
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
        padding: EdgeInsets.zero,
        iconSize: 17,
        onPressed: onTap,
        icon: Icon(icon, color: softInk(context)),
      );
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
              title: Text(tr('يظهر في «تصفح»'), style: const TextStyle(fontWeight: FontWeight.w600)),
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
