import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/majlis_cloud.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'majlis.dart' show dateText;
import 'majlis_sheikhs.dart' show studentInvite, sheikhInvite, daysText;
import 'sf.dart';

/// For the developer: the invitations of the students. Each is six digits that open a number of days with
/// a sheikh, given free, or to one who paid by a transfer. A code is used once, by the account that
/// enters it from «معي رمز دعوة».
class StudentCodesScreen extends StatelessWidget {
  const StudentCodesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('رموز دعوة الطلاب')), actions: [
        BarIcon(tooltip: tr('رمز جديد'), icon: const Icon(Sf.add_rounded), onPressed: () => _newCode(context)),
      ]),
      body: StreamBuilder<List<(String, Map<String, dynamic>)>>(
        stream: MajlisCloud.I.studentCodes(),
        builder: (context, snap) {
          final list = snap.data;
          return ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 12, 16, 40)), children: [
            SoftCard(
              tint: brown,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('دعوة طالب'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(tr('أنشئ رمزًا من ستة أرقام وأرسله لمن تريد إدخاله مجانًا، أو لمن دفع بحوالة. يدخله من «معي رمز دعوة» في المقرأة فتبدأ أيامه عند الشيخ، ولا يُستعمل الرمز إلا مرة واحدة.'),
                    style: TextStyle(fontSize: 13.5, height: 1.7, color: softInk(context))),
                const SizedBox(height: 12),
                SoftButton(label: tr('رمز جديد'), icon: Sf.add_rounded, onTap: () => _newCode(context)),
              ]),
            ),
            const SizedBox(height: 14),
            if (snap.hasError)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(tr('تعذّر فتح القائمة. إن كانت قاعدة الرموز لم تُنشر بعد في Firebase فانشرها أولًا.'),
                    textAlign: TextAlign.center, style: TextStyle(color: softInk(context), height: 1.7)),
              )
            else if (list == null)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
            else if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('لا رموز بعد.'), textAlign: TextAlign.center, style: TextStyle(color: softInk(context))),
              )
            else
              for (final e in list) _CodeCard(code: e.$1, d: e.$2),
          ]);
        },
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  final String code;
  final Map<String, dynamic> d;
  const _CodeCard({required this.code, required this.d});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final brown = brownOf(context);
    final used = d['used'] == true;
    final days = (d['days'] as num?)?.toInt() ?? 30;
    final sn = '${d['sn'] ?? ''}';
    // a sheikh's own invitation (the page made for him becomes his) is listed with the students' ones
    final forSheikh = d['kind'] == 'sheikh';
    final note = '${d['note'] ?? ''}';
    final at = (d['at'] as num?)?.toInt() ?? 0;
    final usedAt = (d['usedAt'] as num?)?.toInt() ?? 0;
    const green = Color(0xFF2E7D5B);
    final tone = used ? softInk(context) : green;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(code,
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                      color: used ? softInk(context) : (dark ? Colors.white : const Color(0xFF1F1B14)),
                      decoration: used ? TextDecoration.lineThrough : null)),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Text(tr(used ? 'استُعمل' : 'لم يُستعمل'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: tone)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
              [
                if (forSheikh) ...[
                  tr('دعوة الشيخ إلى صفحته'),
                  if (sn.isNotEmpty) sn,
                ] else ...[
                  sn.isEmpty ? tr('أي شيخ يختاره') : sn,
                  tr(daysText(days)),
                ],
                if (note.isNotEmpty) note,
              ].join(' • '),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
              used && usedAt > 0
                  ? '${tr('أُنشئ')} ${dateText(at)} • ${tr('استُعمل')} ${dateText(usedAt)}'
                  : '${tr('أُنشئ')} ${dateText(at)}',
              style: TextStyle(fontSize: 12, color: softInk(context))),
          const SizedBox(height: 8),
          Row(children: [
            if (!used) ...[
              _act(context, Sf.ios_share_rounded, tr('أرسل'), brown,
                  () => Share.share(forSheikh ? sheikhInvite(sn, code) : studentInvite(code, sheikh: sn, days: days))),
              const SizedBox(width: 8),
              _act(context, Sf.copy_rounded, tr('انسخ'), brown, () {
                Clipboard.setData(ClipboardData(text: code));
                toast(context, tr('نُسخ الرمز'));
              }),
              const SizedBox(width: 8),
            ],
            _act(context, Sf.delete_outline_rounded, tr('احذف'), const Color(0xFFC62828), () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(tr('حذف الرمز؟')),
                  content: Text(tr(used ? 'يُحذف من القائمة فقط، ولا يتغيّر اشتراك من استعمله.' : 'لن يستطيع أحد استعماله بعد الحذف.')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('احذف'))),
                  ],
                ),
              );
              if (ok == true) await MajlisCloud.I.dropCode(code);
            }),
          ]),
        ]),
      ),
    );
  }

  Widget _act(BuildContext context, IconData icon, String label, Color c, VoidCallback onTap) => Material(
        color: c.withValues(alpha: isDark(context) ? 0.18 : 0.09),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: c),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c)),
            ]),
          ),
        ),
      );
}

/// A new invitation: the sheikh it leads to (or any), how long it gives, and a word to remember whose it is.
Future<void> _newCode(BuildContext context) async {
  final mc = MajlisCloud.I;
  final real = [for (final s in mc.sheikhs) if (!s.demo) s];
  var sheikh = '';
  var days = 30;
  final note = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(title: tr('رمز دعوة لطالب'), onClose: () => Navigator.pop(ctx, false)),
          Text(tr('عند من؟'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 6),
          GlassPick<String>(
            wide: true,
            value: sheikh,
            items: [('', tr('أي شيخ يختاره الطالب')), for (final s in real) (s.id, s.name)],
            onChanged: (v) => setS(() => sheikh = v),
          ),
          const SizedBox(height: 14),
          Text(tr('المدة'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 8),
          Pills<int>(values: const [30, 90, 180, 365], selected: days, label: (d) => tr(daysText(d)), onChanged: (v) => setS(() => days = v)),
          const SizedBox(height: 14),
          TextField(
            controller: note,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('لمن؟ (اسمه، أو «مجانًا»، أو «حوالة»)'), helperText: tr('تراه أنت وحدك في القائمة')),
          ),
          const SizedBox(height: 16),
          SoftButton(label: tr('أنشئ الرمز وأرسله'), icon: Sf.ios_share_rounded, onTap: () => Navigator.pop(ctx, true)),
        ]),
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final name = real.where((s) => s.id == sheikh).firstOrNull?.name ?? '';
  final code = await mc.newStudentCode(sheikhId: sheikh, sheikhName: name, days: days, note: note.text);
  if (!context.mounted) return;
  if (code == null) {
    toast(context, tr('تعذّر إنشاء الرمز. تأكد من الإنترنت، ومن نشر قاعدة الرموز في Firebase.'));
    return;
  }
  await Share.share(studentInvite(code, sheikh: name, days: days));
}
