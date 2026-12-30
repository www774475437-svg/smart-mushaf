import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../services/kids.dart' show KidsStore;
import '../services/readers.dart';
import '../services/tr.dart';
import 'browse_kit.dart' show SoftCard, barRoom, softInk;
import 'common.dart';
import 'umrah.dart' show umrahNum;

/// «وضع الأطفال» for the developer: how many children have begun, how many keep to it, whether the parents set their
/// code, how far they have gone and who is furthest. Numbers alone, read when he opens the page.
class KidsDevScreen extends StatefulWidget {
  const KidsDevScreen({super.key});
  @override
  State<KidsDevScreen> createState() => _KidsDevScreenState();
}

class _KidsDevScreenState extends State<KidsDevScreen> {
  KidsSum? _s;
  List<KidUse>? _top;
  bool _bad = false;
  static const _green = Color(0xFF2E7D5B), _blue = Color(0xFF2F6C8A), _gold = Color(0xFFB07A2A), _plum = Color(0xFF6B4FA0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _bad = false);
    try {
      final s = await KidsSum.read();
      List<KidUse> t = const [];
      try {
        t = await KidsSum.top();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _s = s;
          _top = t;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
  }

  String _v(int n) => n < 0 ? '-' : umrahNum(n);

  Widget _cell(IconData i, int? v, String label, Color c, {String? sub}) => Expanded(
        child: SoftCard(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(i, size: 18, color: isDark(context) ? Color.lerp(c, Colors.white, 0.45) : c),
              const SizedBox(width: 7),
              Expanded(child: Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context)))),
            ]),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text(v == null ? '…' : _v(v), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, height: 1.2))),
            Text(sub ?? ' ', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isDark(context) ? Color.lerp(c, Colors.white, 0.45) : c)),
          ]),
        ),
      );

  /// A line with its share of all the children.
  Widget _bar(String label, int n, int of, Color c) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
            Text(_v(n), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(value: of <= 0 || n <= 0 ? 0 : (n / of).clamp(0.0, 1.0), minHeight: 7, color: c, backgroundColor: c.withValues(alpha: isDark(context) ? 0.22 : 0.12)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = _s, top = _top ?? const <KidUse>[];
    final soft = softInk(context);
    final today = KidsStore.dayNo();
    String when(int d) => d == today ? tr('اليوم') : (d == today - 1 ? tr('أمس') : 'قبل ${ar(today - d)} يومًا');
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('وضع الأطفال'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.fromLTRB(0, 8, 0, barRoom(context) + 24), children: [
          if (_bad) Padding(padding: const EdgeInsets.all(30), child: Text(tr('تعذّر جلب الأرقام. تأكد من الإنترنت ثم اسحب الصفحة إلى الأسفل.'), textAlign: TextAlign.center)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              Row(children: [
                _cell(Sf.groups_rounded, s?.all, 'أطفال بدؤوا', _blue, sub: s == null ? null : '${tr('اليوم')} ${_v(s.today)}'),
                const SizedBox(width: 10),
                _cell(Sf.trending_up_rounded, s?.week, 'لعبوا هذا الأسبوع', _green, sub: s == null ? null : (s.all > 0 && s.week >= 0 ? '${ar((s.week * 100 / s.all).round())}٪' : ' ')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _cell(Sf.lock_outline_rounded, s?.coded, 'رمز ولي الأمر', _plum, sub: s == null ? null : '${tr('مقفل الآن')} ${_v(s.locked)}'),
                const SizedBox(width: 10),
                _cell(Sf.flag_outlined, s?.stages, 'مراحل أُنهيت', _gold, sub: s == null ? null : (s.all > 0 && s.stages >= 0 ? '${tr('لكل طفل')} ${(s.stages / s.all).toStringAsFixed(1)}' : ' ')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _cell(Sf.emoji_events_rounded, s?.stars, 'نجوم جُمعت', _gold),
                const SizedBox(width: 10),
                _cell(Sf.access_time_rounded, s?.minutes, 'دقائق التعلم', _blue, sub: s == null ? null : (s.all > 0 && s.minutes >= 0 ? '${tr('لكل طفل')} ${ar((s.minutes / s.all).round())}' : ' ')),
              ]),
            ]),
          ),
          if (s != null) ...[
            GroupCard(title: tr('المتفوقون'), children: [
              for (var i = 0; i < KidsSum.marks.length; i++) _bar('أنهوا ${ar(KidsSum.marks[i])} ${KidsSum.marks[i] > 10 ? 'مرحلة' : 'مراحل'} فأكثر', s.over[i], s.all, _green),
            ]),
            GroupCard(title: tr('الطريق الذي اختاروه'), children: [
              for (final (i, t) in const [(0, 'السهل'), (1, 'المتوسط'), (2, 'القوي')]) _bar(tr(t), s.levels[i], s.all, _blue),
            ]),
          ],
          if (top.isNotEmpty)
            GroupCard(title: tr('أبعدهم في الخريطة'), children: [
              for (final (i, k) in top.indexed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(children: [
                    SizedBox(width: 26, child: Text(ar(i + 1), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: soft))),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('طفل ${k.who.no}${k.who.name.isEmpty ? '' : ' • ${tr('حساب')} ${k.who.name}'}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text('${ar(k.days)} ${tr('أيام')} • ${ar(k.minutes)} ${tr('دقيقة')} • ${when(k.last)}${k.coded ? ' • ${tr('برمز')}' : ''}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${ar(k.stages)} ${tr('مرحلة')}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                      Text('${ar(k.stars)} ${tr('نجمة')}', style: TextStyle(fontSize: 12.5, color: soft)),
                    ]),
                  ]),
                ),
            ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 10, 28, 0),
            child: Text(tr('أرقام فقط، تصل مع إحصائيات التطبيق في ورقة واحدة لكل هاتف. لا يصل اسم الطفل ولا صوته ولا إجاباته. تظهر لمن عنده الإصدار الذي أُضيفت فيه.'),
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
          ),
        ]),
      ),
    );
  }
}
