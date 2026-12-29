import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Icon;

import '../data/api.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../ui/sf.dart';
import 'common.dart';

/// رقم الفتوى في مربع صغير، بشكل واحد في التطبيق كله.
class NumTag extends StatelessWidget {
  final Object n;
  const NumTag(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: Pal.accent(context).withValues(alpha: isDark(context) ? .18 : .09), borderRadius: BorderRadius.circular(8)),
        child: Text('$n', style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, fontWeight: FontWeight.w700, color: Pal.accent(context), height: 1.5)),
      );
}

class FatwaCard extends StatelessWidget {
  final Json f;
  final VoidCallback onTap;
  final bool small;
  const FatwaCard(this.f, {super.key, required this.onTap, this.small = false});
  @override
  Widget build(BuildContext context) {
    final m = Pal.muted(context), body = '${f['summary'] ?? ''}'.isNotEmpty ? '${f['summary']}' : '${f['question'] ?? ''}'.isNotEmpty ? '${f['question']}' : '${f['head'] ?? ''}';
    final at = (f['published_at'] as num? ?? 0).toInt(), fresh = DateTime.now().millisecondsSinceEpoch - at < 6 * 86400000;
    return SoftCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${f['title']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: kUiFont, fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.55)),
        if (!small && body.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(body.replaceAll(RegExp(r'\s+'), ' '), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: kUiFont, fontSize: 14, height: 1.65, color: m)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          NumTag(f['id']),
          const SizedBox(width: 9),
          Expanded(child: Text(sheikhOf(f), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: m))),
          if (f['has_audio'] == 1) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Icon(CupertinoIcons.speaker_2_fill, size: 15, color: m)),
          Text(fresh ? ago(at) : '${(f['dates'] as Map?)?['h'] ?? ''}', style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: m)),
        ]),
      ]),
    );
  }
}

/// نص الفتوى كاملًا كما يُرسل في رسالة.
String fatwaText(Json f) => [
      '${f['title']}',
      if ('${f['question']}'.isNotEmpty) 'السؤال:\n${_wa(f['question'])}',
      if ('${f['summary'] ?? ''}'.isNotEmpty) 'الملخص:\n${_wa(f['summary'])}',
      'الجواب:\n${_wa(f['answer'])}',
      'أجاب عنها: ${sheikhOf(f)}\nرقم الفتوى: ${f['id']}\n${link(f['id'] as int)}',
    ].join('\n\n');

// الخط العريض في واتساب نجمة واحدة لا نجمتان
String _wa(Object? t) => '$t'.replaceAll(RegExp(r'\*{2,}'), '*').trim();

const scholars =
    'الإمام أحمد|أحمد بن حنبل|البخاري|رواه مسلم|الترمذي|النسائي|أبو داود|أبي داود|ابن ماجه|ابن ماجة|الدارقطني|البيهقي|الطبراني|ابن خزيمة|ابن حبان|شيخ الإسلام ابن تيمية|ابن تيمية|ابن القيم|ابن كثير|ابن قدامة|ابن حجر|ابن رجب|ابن عبد البر|النووي|الشافعي|أبو حنيفة|القرطبي|الشوكاني|الصنعاني|ابن باز|ابن عثيمين|العثيمين|الألباني|الوادعي|الفوزان|الحجوري';
final _mark = RegExp('(﴿[^﴾]+﴾|\\{[^}]{3,}\\})|(«[^»]{3,}»|"[^"\\n]{8,}")|(https?://\\S+[^\\s.,،؛)])|(?<![\\p{L}\\p{M}])((?:$scholars))(?![\\p{L}\\p{M}])|(?<![\\d\\p{L}])#?(\\d{4,7})(?!\\d)|\\*{1,2}([^*\\n]{2,300})\\*{1,2}', unicode: true);

/// نص السؤال أو الجواب: الآيات والأحاديث وأسماء العلماء بألوانها، وأرقام الفتاوى روابط تفتحها.
class RichAnswer extends StatefulWidget {
  final String text;
  final double size;
  final Set<int> refs;
  final void Function(int)? onRef;
  const RichAnswer(this.text, {super.key, this.size = 21, this.refs = const {}, this.onRef});
  @override
  State<RichAnswer> createState() => _RichAnswerState();
}

class _RichAnswerState extends State<RichAnswer> {
  final List<TapGestureRecognizer> _taps = [];
  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  TapGestureRecognizer _tap(VoidCallback f) {
    final t = TapGestureRecognizer()..onTap = f;
    _taps.add(t);
    return t;
  }

  List<InlineSpan> _spans(String l, bool dark) {
    final out = <InlineSpan>[];
    var at = 0;
    for (final m in _mark.allMatches(l)) {
      if (m.start > at) out.add(TextSpan(text: l.substring(at, m.start)));
      final s = m[0]!;
      if (m[1] != null) {
        out.add(TextSpan(text: s, style: TextStyle(color: dark ? const Color(0xFF86CFA6) : const Color(0xFF1C6B45))));
      } else if (m[2] != null) {
        out.add(TextSpan(text: s, style: TextStyle(color: dark ? const Color(0xFF8FCFDF) : const Color(0xFF0F5F73))));
      } else if (m[3] != null) {
        out.add(TextSpan(text: s, style: TextStyle(color: Pal.accent(context), fontSize: widget.size * .8), recognizer: _tap(() => openUrl(context, s))));
      } else if (m[4] != null) {
        out.add(TextSpan(text: s, style: TextStyle(color: dark ? const Color(0xFFE8A98C) : const Color(0xFF8A3A1C))));
      } else if (m[5] != null) {
        final n = int.parse(m[5]!);
        out.add(widget.refs.contains(n) && widget.onRef != null
            ? TextSpan(text: s, style: TextStyle(fontFamily: kUiFont, fontWeight: FontWeight.w700, fontSize: widget.size * .84, color: Pal.accent(context), decoration: TextDecoration.underline), recognizer: _tap(() => widget.onRef!(n)))
            : TextSpan(text: s));
      } else {
        out.add(TextSpan(text: m[6], style: const TextStyle(fontWeight: FontWeight.w700)));
      }
      at = m.end;
    }
    if (at < l.length) out.add(TextSpan(text: l.substring(at)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final dark = isDark(context), lines = widget.text.split(RegExp(r'\n+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return SelectionArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, l) in lines.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 9),
            child: Text.rich(
              TextSpan(children: _spans(l.replaceFirst(RegExp(r'^#{1,3} '), ''), dark)),
              textAlign: TextAlign.start,
              style: TextStyle(
                  fontFamily: 'Amiri', fontSize: widget.size, height: 1.95, color: inkOf(context), fontWeight: (l.length < 64 && l.endsWith(':')) || l.startsWith('#') ? FontWeight.w700 : FontWeight.w400),
            ),
          ),
      ]),
    );
  }
}

/// عنوان قسم في صفحة، وبجانبه «الكل».
class Heading extends StatelessWidget {
  final String text;
  final VoidCallback? all;
  const Heading(this.text, {super.key, this.all});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 22, 12, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontFamily: kUiFont, fontSize: 19, fontWeight: FontWeight.w700))),
          if (all != null) TextButton(onPressed: all, child: const Text('الكل')) else const SizedBox(height: 40),
        ]),
      );
}

/// يجلب ثم يعرض، ومعه حال الانتظار وحال الخطأ وزر الإعادة. وما حُفظ في الجهاز يظهر فورًا ريثما يصل الجديد.
class Loaded extends StatefulWidget {
  final Future<Json> Function() load;
  final Future<Json?> Function()? kept;
  final Widget Function(BuildContext, Json, Future<void> Function()) builder;
  const Loaded({super.key, required this.load, required this.builder, this.kept});
  @override
  State<Loaded> createState() => LoadedState();
}

class LoadedState extends State<Loaded> {
  Json? _j;
  String? _err;
  @override
  void initState() {
    super.initState();
    widget.kept?.call().then((k) {
      if (mounted && _j == null && k != null) setState(() => _j = k);
    });
    reload();
  }

  Future<void> reload() async {
    try {
      final j = await widget.load();
      if (mounted) {
        setState(() {
          _j = j;
          _err = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_j != null) return widget.builder(context, _j!, reload);
    if (_err == null) return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator.adaptive()));
    return EmptyState(
        icon: _err!.contains('الشبكة') ? CupertinoIcons.wifi_slash : CupertinoIcons.exclamationmark_circle,
        text: _err!,
        action: SizedBox(
            width: 190,
            child: SoftButton(
                label: 'إعادة المحاولة',
                soft: true,
                onTap: () {
                  setState(() => _err = null);
                  reload();
                })));
  }
}

/// حقل نص بعنوانه.
class Field extends StatelessWidget {
  final String label;
  final TextEditingController c;
  final int lines, max;
  final String? hint, note;
  final bool ltr, secret, amiri, readOnly;
  final TextInputType? type;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? fill;
  const Field(this.label, this.c, {super.key, this.lines = 1, this.max = 200, this.hint, this.note, this.ltr = false, this.secret = false, this.amiri = false, this.readOnly = false, this.type, this.onChanged, this.fill});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (label.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(start: 6, bottom: 6), child: Text(label, style: const TextStyle(fontFamily: kUiFont, fontSize: 14.5, fontWeight: FontWeight.w700))),
          TextField(
              controller: c,
              minLines: lines,
              maxLines: secret ? 1 : (lines > 1 ? lines + 14 : 1),
              maxLength: max,
              obscureText: secret,
              readOnly: readOnly,
              autofillHints: fill,
              keyboardType: lines > 1 ? TextInputType.multiline : type,
              textDirection: ltr ? TextDirection.ltr : null,
              onChanged: onChanged,
              style: amiri ? const TextStyle(fontFamily: 'Amiri', fontSize: 20, height: 1.9) : const TextStyle(fontFamily: kUiFont, fontSize: 16, height: 1.7),
              decoration: InputDecoration(hintText: hint, hintMaxLines: 3, counterText: '', helperText: note, helperMaxLines: 3, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13))),
        ]),
      );
}

/// اختيار واحد من قائمة، بشكل واحد في التطبيق كله.
class Pick<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  const Pick(this.label, {super.key, required this.value, required this.items, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsetsDirectional.only(start: 6, bottom: 6), child: Text(label, style: const TextStyle(fontFamily: kUiFont, fontSize: 14.5, fontWeight: FontWeight.w700))),
          Material(
            color: Pal.card(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Pal.line(context))),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                final r = await showModalBottomSheet<(T,)>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (s) => DraggableScrollableSheet(
                        expand: false,
                        initialChildSize: items.length > 8 ? .75 : .45,
                        maxChildSize: .95,
                        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.only(bottom: 30), children: [
                              for (final (v, t) in items)
                                ListTile(
                                    contentPadding: EdgeInsetsDirectional.only(start: t.startsWith('— ') ? 44 : 24, end: 24),
                                    title: Text(t.replaceFirst('— ', ''), style: TextStyle(fontFamily: kUiFont, fontSize: 16.5, fontWeight: t.startsWith('— ') ? FontWeight.w500 : FontWeight.w700)),
                                    trailing: v == value ? Icon(CupertinoIcons.checkmark_alt, color: Pal.accent(context)) : null,
                                    onTap: () => Navigator.pop(s, (v,))),
                            ])));
                if (r != null) onChanged(r.$1);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  Expanded(child: Text(items.where((e) => e.$1 == value).map((e) => e.$2.replaceFirst('— ', '')).firstOrNull ?? '', style: const TextStyle(fontFamily: kUiFont, fontSize: 16))),
                  Icon(CupertinoIcons.chevron_down, size: 17, color: Pal.muted(context)),
                ]),
              ),
            ),
          ),
        ]),
      );
}

class Tick extends StatelessWidget {
  final String text;
  final String? note;
  final bool value;
  final ValueChanged<bool> onChanged;
  const Tick(this.text, {super.key, this.note, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: MergeSemantics(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onChanged(!value),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(text, style: const TextStyle(fontFamily: kUiFont, fontSize: 15.5, fontWeight: FontWeight.w700)),
                  if (note != null) Text(note!, style: TextStyle(fontFamily: kUiFont, fontSize: 13, height: 1.6, color: Pal.muted(context))),
                ])),
                const SizedBox(width: 10),
                Switch.adaptive(value: value, onChanged: onChanged),
              ]),
            ),
          ),
        ),
      );
}

List<(String, String)> chapterItems(List<Json> ch, {String first = 'كل الأبواب'}) => [
      ('', first),
      for (final c in ch) ...[('${c['id']}', '${c['name']}'), for (final s in rows(c['subs'])) ('${s['id']}', '— ${s['name']}')],
    ];
