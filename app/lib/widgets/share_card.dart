import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../data/api.dart';
import '../theme.dart';
import '../ui/kit.dart';
import 'fatwa.dart';

/// صور الفتوى للمشاركة: الفتوى كاملة، وإن طالت وُزّعت على صور متساوية المقاس بخط واحد.
/// هي نفسها صور الموقع (server/public/card.js)، فما تغيّر هنا يُغيَّر هناك.
const _w = 1080.0, _m = 64.0, _pad = 58.0, _top = 166.0, _foot = 116.0, _max = 1800.0, _in = _w - 2 * (_m + _pad);
const _ink = Color(0xFF1B2530), _main = Color(0xFF0F4C5C), _askC = Color(0xFFB4552D), _sumC = Color(0xFF94661F), _dim = Color(0xFF6A6558);
final _hue = RegExp('(﴿[^﴾]+﴾|\\{[^}]{3,}\\})|(«[^»]{3,}»|"[^"\\n]{8,}")|(?<![\\p{L}\\p{M}])((?:$scholars))(?![\\p{L}\\p{M}])', unicode: true);

class _Line {
  final TextPainter p;
  final double y, h, before;
  final bool stay;
  final String part;
  final Color col;
  const _Line(this.p, this.y, this.h, this.before, this.stay, this.part, this.col);
}

List<_Line> _wrap(String t, double size, bool bold, Color color, double lh, double before, bool stay, {bool keep = false, String part = '', Color col = _main}) {
  final spans = <InlineSpan>[];
  var at = 0;
  for (final m in _hue.allMatches(t)) {
    if (m.start > at) spans.add(TextSpan(text: t.substring(at, m.start)));
    spans.add(TextSpan(text: m[0], style: TextStyle(color: m[1] != null ? const Color(0xFF1C6B45) : m[2] != null ? const Color(0xFF0F5F73) : const Color(0xFF8A3A1C))));
    at = m.end;
  }
  spans.add(TextSpan(text: t.substring(at)));
  final p = TextPainter(
      text: TextSpan(children: spans, style: TextStyle(fontFamily: 'Amiri', fontSize: size, height: lh, color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.rtl,
      textAlign: stay ? TextAlign.start : TextAlign.justify,
      strutStyle: StrutStyle(fontFamily: 'Amiri', fontSize: size, height: lh, forceStrutHeight: true))
    ..layout(minWidth: _in, maxWidth: _in);
  final n = p.computeLineMetrics().length, h = p.height / n;
  return [for (var i = 0; i < n; i++) _Line(p, i * h, h, i > 0 ? 0 : before, stay || keep || n > 2 && (i == 0 || i == n - 2), part, col)];
}

List<_Line> _build(Json f, double s) {
  final out = _wrap('${f['title']}', s * 1.26, true, _ink, 1.62, 0, true);
  for (final (name, text, col) in [('السؤال', f['question'], _askC), ('الملخص', f['summary'], _sumC), ('الجواب', f['answer'], _main)]) {
    final ps = '${text ?? ''}'.replaceAll('\r', '').split(RegExp(r'\n+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (ps.isEmpty) continue;
    out.addAll(_wrap(name, s * .9, true, col, 1.7, s * .75, true));
    for (final (i, raw) in ps.indexed) {
      final bold = RegExp(r'^#|^\*+[^*]+\*+[:：.؟]?$').hasMatch(raw) || raw.length < 64 && RegExp(r'[:：]\**$').hasMatch(raw), t = raw.replaceAll(RegExp(r'^#{1,3} |\*'), '').trim();
      if (t.isNotEmpty) out.addAll(_wrap(t, s, bold, _ink, 1.76, i > 0 ? s * .22 : 0, false, keep: bold, part: name, col: col));
    }
  }
  return out;
}

List<List<_Line>> _paginate(List<_Line> l, double h, double s) {
  final room = h - _top - _foot - 84, pages = <List<_Line>>[];
  var a = 0;
  while (a < l.length) {
    final more = a > 0 && l[a].part.isNotEmpty && l[a].part == l[a - 1].part ? _wrap('تتمة ${l[a].part}', s * .8, true, l[a].col, 1.7, 0, true) : const <_Line>[];
    var y = more.fold(0.0, (n, x) => n + x.h), b = a, ok = -1;
    while (b < l.length) {
      final x = l[b].h + (b > a ? l[b].before : 0);
      if (y + x > room) break;
      y += x;
      if (!l[b].stay || b == l.length - 1) ok = b;
      b++;
    }
    if (b < l.length) b = ok >= a ? ok + 1 : math.max(b, a + 1);
    pages.add([...more, ...l.sublist(a, b)]);
    a = b;
  }
  return pages;
}

(double, List<List<_Line>>) _plan(Json f) {
  var l = <_Line>[];
  var s = 32.0, n = 0;
  final built = <double, List<_Line>>{};
  bool fits(int k, List<double> sizes, [double h = _max]) {
    for (final z in sizes) {
      final x = built.putIfAbsent(z, () => _build(f, z)), c = _paginate(x, h, z).length;
      if (c <= k) {
        l = x;
        s = z;
        n = c;
        return true;
      }
    }
    return false;
  }

  if (!fits(1, [46, 44, 42, 40], 1350) && !fits(1, [40, 38, 36]) && !fits(2, [40, 38, 36]) && !fits(3, [40, 38, 36]) && !fits(4, [38, 36, 34, 32, 30])) {
    l = _build(f, s);
    n = _paginate(l, _max, s).length;
  }
  // أقصر طول يكفي، فتتساوى الصور ويتوزع الكلام عليها
  var lo = 1080, hi = _max.toInt();
  while (lo < hi) {
    final m = (lo + hi) >> 1;
    if (_paginate(l, m.toDouble(), s).length <= n) {
      hi = m;
    } else {
      lo = m + 1;
    }
  }
  return (lo.toDouble(), _paginate(l, lo.toDouble(), s));
}

Future<List<Uint8List>> fatwaPictures(Json f) async {
  final (h, pages) = _plan(f);
  final out = <Uint8List>[];
  final mark = (await (await ui.instantiateImageCodec((await rootBundle.load('assets/images/icon.png')).buffer.asUint8List(), targetWidth: 148)).getNextFrame()).image;
  for (final (i, rows) in pages.indexed) {
    final rec = ui.PictureRecorder(), c = Canvas(rec), fill = Paint();
    TextPainter say(String t, double size, bool b, Color col, [TextDirection d = TextDirection.rtl]) =>
        TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Amiri', fontSize: size, height: 1.4, color: col, fontWeight: b ? FontWeight.w700 : FontWeight.w400)), textDirection: d, maxLines: 1)..layout();
    void box(double l, double t, double w, double hh, Color col) => c.drawRect(Rect.fromLTWH(l, t, w, hh), fill..color = col);
    box(0, 0, _w, h, const Color(0xFFF3EFE4));
    box(_m, _top - 8, _w - 2 * _m, h - _top - _foot + 8, const Color(0xFFE2DCCB));
    box(_m + 2, _top - 8, _w - 2 * _m - 4, h - _top - _foot + 6, const Color(0xFFFFFDF8));
    final tag = say('فتوى رقم ${f['id']}', 34, true, Colors.white), tw = tag.width + 60;
    box(_m, _top - 10, _w - 2 * _m, 10, _main);
    box(_w - _m - tw, _top - 92, tw, 84, _main);
    tag.paint(c, Offset(_w - _m - 30 - tag.width, _top - 50 - tag.height / 2));
    if (pages.length > 1) {
      final n = say('${i + 1} من ${pages.length}', 30, true, _main);
      n.paint(c, Offset(_w - _m - tw - 24 - n.width, _top - 50 - n.height / 2));
    }
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(_m, _top - 100, 74, 74), const Radius.circular(18)));
    c.drawImageRect(mark, Rect.fromLTWH(0, 0, mark.width.toDouble(), mark.height.toDouble()), const Rect.fromLTWH(_m, _top - 100, 74, 74), Paint()..filterQuality = FilterQuality.high);
    c.restore();
    final name = say(AppConfig.name, 36, true, _main);
    name.paint(c, Offset(_m + 92, _top - 63 - name.height / 2));
    var y = _top + 40;
    for (final (k, l) in rows.indexed) {
      if (k > 0) y += l.before;
      c.save();
      c.clipRect(Rect.fromLTWH(_m, y, _w - 2 * _m, l.h));
      l.p.paint(c, Offset(_m + _pad, y - l.y));
      c.restore();
      y += l.h;
    }
    final url = say(link(f['id'] as int).replaceFirst(RegExp('^https?://'), ''), 28, false, _dim, TextDirection.ltr);
    var bs = 32.0, by = say('المجيب: ${sheikhOf(f)}', bs, false, _dim);
    while (by.width > _w - 2 * _m - url.width - 40 && bs > 20) {
      by = say('المجيب: ${sheikhOf(f)}', --bs, false, _dim);
    }
    final fy = h - _foot + 54;
    url.paint(c, Offset(_m, fy - url.height / 2));
    by.paint(c, Offset(_w - _m - by.width, fy - by.height / 2));
    final im = await rec.endRecording().toImage(_w.toInt(), h.toInt());
    out.add((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    im.dispose();
  }
  mark.dispose();
  return out;
}

Future<void> shareFatwa(BuildContext c, Json f) => showModalBottomSheet<void>(context: c, isScrollControlled: true, useSafeArea: true, builder: (_) => ShareSheet(f));

class ShareSheet extends StatefulWidget {
  final Json f;
  const ShareSheet(this.f, {super.key});
  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  List<Uint8List>? _l;
  bool _bad = false;
  Json get f => widget.f;
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  @override
  void initState() {
    super.initState();
    // بعد انفتاح الورقة، حتى لا يتقطع ظهورها
    Future.delayed(const Duration(milliseconds: 320), () async {
      try {
        final l = await fatwaPictures(f);
        if (mounted) setState(() => _l = l);
      } catch (_) {
        if (mounted) setState(() => _bad = true);
      }
    });
  }

  Future<void> _go(BuildContext b, {String? text, List<XFile>? files}) async {
    final box = b.findRenderObject() as RenderBox?, nav = Navigator.of(context);
    try {
      await SharePlus.instance.share(ShareParams(text: text, files: files, sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size));
      nav.pop();
    } catch (_) {
      if (mounted) toast(context, 'تعذّرت المشاركة', bad: true);
    }
  }

  Future<void> _pics(BuildContext b) async {
    final cap = '${f['title']}\n\nرابط الفتوى كاملة:\n${link(f['id'] as int)}', l = _l!, id = f['id'];
    final files = [for (final (i, x) in l.indexed) XFile.fromData(x, mimeType: 'image/png', name: 'fatwa-$id${l.length > 1 ? '-${i + 1}' : ''}.png')];
    // واتساب في الآيفون يأخذ الصور دون النص، فيُنسخ الرابط ليُلصق تحتها
    if (_ios) await Clipboard.setData(ClipboardData(text: cap));
    if (b.mounted) await _go(b, text: _ios ? null : cap, files: files);
  }

  @override
  Widget build(BuildContext context) {
    final m = Pal.muted(context), n = _l?.length ?? 0, h = math.min(320.0, MediaQuery.sizeOf(context).height * .38);
    return SafeArea(
        child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.symmetric(horizontal: 22), child: Text('مشاركة الفتوى', style: TextStyle(fontFamily: kUiFont, fontSize: 19, fontWeight: FontWeight.w700))),
              const SizedBox(height: 12),
              SizedBox(
                  height: h,
                  child: _bad
                      ? Center(child: Text('تعذّر تجهيز الصور، وبقيت مشاركة النص والرابط.', style: TextStyle(color: m)))
                      : _l == null
                          ? Center(child: Text('تُجهّز الصور…', style: TextStyle(color: m)))
                          : ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              itemCount: n,
                              separatorBuilder: (_, __) => const SizedBox(width: 10),
                              itemBuilder: (_, i) => Semantics(image: true, label: 'الصورة ${i + 1} من $n', child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(_l![i], height: h, fit: BoxFit.contain, filterQuality: FilterQuality.medium))))),
              if (_ios && n > 0) Padding(padding: const EdgeInsets.fromLTRB(22, 10, 22, 0), child: Text('الرابط مكتوب في الصورة، ويُنسخ أيضًا لتلصقه تحتها في واتساب.', style: TextStyle(fontFamily: kUiFont, fontSize: 13, height: 1.6, color: m))),
              Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Column(children: [
                    if (!_bad) Builder(builder: (b) => SoftButton(label: n > 1 ? '$n صور مع الرابط' : 'الصورة مع الرابط', icon: CupertinoIcons.photo, onTap: _l == null ? null : () => _pics(b))),
                    const SizedBox(height: 8),
                    Builder(builder: (b) => SoftButton(soft: true, label: 'النص كاملًا مع الرابط', icon: CupertinoIcons.text_alignright, onTap: () => _go(b, text: fatwaText(f)))),
                    const SizedBox(height: 8),
                    Builder(builder: (b) => SoftButton(soft: true, label: 'الرابط وحده', icon: CupertinoIcons.link, onTap: () => _go(b, text: '${f['title']}\n${link(f['id'] as int)}'))),
                  ])),
            ])));
  }
}
