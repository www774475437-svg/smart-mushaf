import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;

import '../services/promo.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'umrah.dart' show KiswahCard;

/// «بطاقة الإعلان» in the developer's box: the card that stands first at the head of «تصفح» for
/// everyone (the Umrah offers, or any announcement). He writes its words and its link, and shows or
/// hides it; a look at it as it will stand is under the fields.
class PromoDevScreen extends StatefulWidget {
  const PromoDevScreen({super.key});
  @override
  State<PromoDevScreen> createState() => _PromoDevScreenState();
}

class _PromoDevScreenState extends State<PromoDevScreen> {
  final p = PromoStore.I;
  late final _title = TextEditingController(text: p.title);
  late final _text = TextEditingController(text: p.text);
  late final _button = TextEditingController(text: p.button);
  late final _link = TextEditingController(text: p.link);
  late final _terms = TextEditingController(text: p.terms);
  late final _ends = TextEditingController(text: p.ends);
  late bool _on = p.on;
  late bool _umrah = p.umrah;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _button.dispose();
    _link.dispose();
    _terms.dispose();
    _ends.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final link = _link.text.trim();
    if (_on && _title.text.trim().isEmpty) {
      toast(context, tr('اكتب عنوان الإعلان أولًا'));
      return;
    }
    if (_umrah && _ends.text.trim().isNotEmpty && DateTime.tryParse(_ends.text.trim()) == null) {
      toast(context, tr('اكتب آخر يوم هكذا: 2027-01-31'));
      return;
    }
    if (link.isNotEmpty && !link.startsWith('https://')) {
      toast(context, tr('الرابط يبدأ بـ https://'));
      return;
    }
    setState(() => _busy = true);
    final ok = await p.save(on: _on, title: _title.text, text: _text.text, button: _button.text, link: link, umrah: _umrah, terms: _terms.text, ends: _ends.text);
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, tr(ok ? 'حُفظ، ويراه الجميع الآن' : 'تعذّر الحفظ، تأكد من الإنترنت'));
  }

  Widget _field(TextEditingController c, String label, {String hint = '', int lines = 1, int max = 60}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines,
          maxLength: max,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr(label), hintText: hint.isEmpty ? null : tr(hint), counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('بطاقة الإعلان'))),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, barRoom(context) + 20), children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
            child: SwitchListTile(
              title: Text(tr('تظهر للجميع في أعلى «تصفح»'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('أول بطاقة في الشريط العلوي')),
              value: _on,
              onChanged: (v) => setState(() => _on = v),
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
            child: SwitchListTile(
              title: Text(tr('البطاقة لمسابقة العمرة'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('زرّها يفتح صفحة المسابقة داخل التطبيق: التسجيل، ورابط كل مشارك وعدد من جاء عن طريقه')),
              value: _umrah,
              onChanged: (v) => setState(() => _umrah = v),
            ),
          ),
          const SizedBox(height: 14),
          _field(_title, 'العنوان', hint: 'مثل: عمرة رمضان مع مكتب …', max: 40),
          _field(_text, 'السطر تحته', hint: 'سطر أو سطران عن العرض', lines: 2, max: 110),
          _field(_button, 'كلمة الزر', hint: 'مثل: التفاصيل', max: 18),
          if (!_umrah) _field(_link, 'الرابط الذي يفتحه الزر', hint: 'https://', max: 300),
          if (_umrah) _field(_ends, 'آخر يوم للمسابقة', hint: '2027-01-31', max: 10),
          if (_umrah) _field(_terms, 'شروط المسابقة', hint: 'الجائزة، وآخر يوم، وكيف يُختار الفائز', lines: 6, max: 900),
          if (_umrah)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(tr('من يسجّل يصلك اسمه وبلده ووسيلة التواصل ورمز رابطه رسالةً في «الرسائل» عندك.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
            ),
          const SizedBox(height: 4),
          Text(tr('كما ستظهر'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
          const SizedBox(height: 8),
          PromoFace(
              title: _title.text.trim().isEmpty ? tr('العنوان') : _title.text.trim(),
              text: _text.text.trim(),
              button: _button.text.trim().isEmpty ? tr('التفاصيل') : _button.text.trim(),
              kaaba: _umrah),
          const SizedBox(height: 18),
          SoftButton(label: tr(_busy ? 'جارٍ الحفظ…' : 'احفظ'), icon: Sf.check_rounded, onTap: _busy ? null : _save),
        ]),
      );
}

/// The colour the developer's card had at first; kept for what still names it.
const kPromoTone = Color(0xFF1E6B52);

/// The developer's card as it stands at the head of «تصفح»: a pane in the app's own colour, the same
/// as the heads of its pages, with the app's own button on it. The look under the fields and the card
/// itself are this one widget, so what he sees is what everyone gets.
class PromoFace extends StatelessWidget {
  final String title, text, button;
  final VoidCallback? onTap;

  /// The card of the Umrah contest: the Kaaba stands as its mark, and the days left beside its button.
  final bool kaaba;
  final String note;
  const PromoFace({super.key, required this.title, required this.text, required this.button, this.onTap, this.kaaba = false, this.note = ''});
  @override
  Widget build(BuildContext context) {
    final tone = paneTone(context);
    final on = ThemeData.estimateBrightnessForColor(tone) == Brightness.dark ? Colors.white : const Color(0xFF1F1B14);
    return SizedBox(
      height: 148,
      child: DarkHead(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              kaaba
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Transform.rotate(
                        angle: -0.10,
                        child: DecoratedBox(
                          decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 6))]),
                          child: const KiswahCard(width: 78, name: '', code: ''),
                        ),
                      ),
                    )
                  : TintSquare(Sf.mosque_rounded, tone, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: paneInk(context), fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
                  const SizedBox(height: 2),
                  if (text.isNotEmpty) Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: softInk(context), fontSize: 12.5, height: 1.6)),
                  const Spacer(),
                  if (button.isNotEmpty)
                    Row(children: [
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 9, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.10)!, tone]),
                        boxShadow: [BoxShadow(color: tone.withValues(alpha: 0.24), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(button, style: TextStyle(color: on, fontSize: 12.5, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 2),
                        FwdIcon(color: on, size: 15),
                      ]),
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Flexible(child: Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: softInk(context)))),
                    ],
                    ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
