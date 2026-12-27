import 'package:flutter/material.dart' hide Icon;

import '../services/new_ver.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'sf.dart';

/// At the head of «تصفح», only on a phone whose version is older than the store's: a word that a new
/// version is out, and a press that opens the store on the app's own page.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: NewVer.has,
        builder: (context, has, _) => !has
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: SoftCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 13, 14),
                  onTap: NewVer.open,
                  child: Row(children: [
                    TintSquare(Sf.arrow_downward_rounded, const Color(0xFF34C759), size: 46, full: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('صدر تحديث جديد'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                        Text(tr('حدّث التطبيق لتصلك آخر الإصلاحات والإضافات'), maxLines: 2, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                      ]),
                    ),
                    FwdIcon(color: softInk(context)),
                  ]),
                ),
              ),
      );
}

/// Once in three days, a little after the app opens and only while its first page is in sight: the same
/// word in the middle of the screen, with «حدّث الآن» and «لاحقًا».
Future<void> remindNewVer(BuildContext context) async {
  if (!NewVer.has.value) return;
  await Future.delayed(const Duration(seconds: 5));
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  if (!await NewVer.due()) return;
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: Text(tr('صدر تحديث جديد')),
      content: Text(tr('حدّث «تبيان القرآن» لتصلك آخر الإصلاحات والإضافات.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لاحقًا'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حدّث الآن'))),
      ],
    ),
  );
  if (go == true) NewVer.open();
}
