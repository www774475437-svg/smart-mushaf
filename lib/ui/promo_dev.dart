import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;

import '../services/promo.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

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
  late bool _on = p.on;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _button.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final link = _link.text.trim();
    if (_on && _title.text.trim().isEmpty) {
      toast(context, tr('اكتب عنوان الإعلان أولًا'));
      return;
    }
    if (link.isNotEmpty && !link.startsWith('https://')) {
      toast(context, tr('الرابط يبدأ بـ https://'));
      return;
    }
    setState(() => _busy = true);
    final ok = await p.save(on: _on, title: _title.text, text: _text.text, button: _button.text, link: link);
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
          const SizedBox(height: 14),
          _field(_title, 'العنوان', hint: 'مثل: عمرة رمضان مع مكتب …', max: 40),
          _field(_text, 'السطر تحته', hint: 'سطر أو سطران عن العرض', lines: 2, max: 110),
          _field(_button, 'كلمة الزر', hint: 'مثل: التفاصيل', max: 18),
          _field(_link, 'الرابط الذي يفتحه الزر', hint: 'https://', max: 300),
          const SizedBox(height: 4),
          Text(tr('كما ستظهر'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
          const SizedBox(height: 8),
          PromoFace(title: _title.text.trim().isEmpty ? tr('العنوان') : _title.text.trim(), text: _text.text.trim(), button: _button.text.trim()),
          const SizedBox(height: 18),
          SoftButton(label: tr(_busy ? 'جارٍ الحفظ…' : 'احفظ'), icon: Sf.check_rounded, onTap: _busy ? null : _save),
        ]),
      );
}

/// The colour of the developer's card.
const kPromoTone = Color(0xFF1E6B52);

/// The developer's card as it stands at the head of «تصفح».
class PromoFace extends StatelessWidget {
  final String title, text, button;
  const PromoFace({super.key, required this.title, required this.text, required this.button});
  @override
  Widget build(BuildContext context) => Container(
        height: 148,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color.lerp(kPromoTone, Colors.white, 0.10)!, Color.lerp(kPromoTone, Colors.black, 0.30)!],
          ),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.4)),
              if (text.isNotEmpty)
                Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.86), fontSize: 13, height: 1.6)),
              if (button.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(14)),
                  child: Text(button, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                ),
              ],
            ]),
          ),
          const SizedBox(width: 12),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: const Icon(Sf.mosque_rounded, color: Colors.white, size: 30),
          ),
        ]),
      );
}
