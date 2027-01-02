import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'glass_sheet.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../services/share.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../services/use_time.dart';
import 'account.dart';
import 'arena.dart' show ArenaMine;
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart';
import 'durar_forum.dart' show DmScreen;
import 'kutub.dart';
import 'player.dart' show WatchBgDevScreen;
import 'tasmee.dart';

const _green = Color(0xFF2E8B63), _red = Color(0xFFB3463F);

Future<String?> _askText(BuildContext context, String title, {String initial = '', String hint = '', int lines = 1}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (x) => GlassDialog(
      title: Text(tr(title)),
      content: TextField(controller: c, autofocus: true, minLines: lines, maxLines: lines < 2 ? 1 : 12, decoration: InputDecoration(hintText: tr(hint))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(x), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(x, c.text), child: Text(tr('حفظ'))),
      ],
    ),
  );
}

Widget _title(BuildContext c, String t) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
      child: Text(tr(t), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
    );

Widget _tile(BuildContext c, IconData i, String t, String sub, VoidCallback onTap, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(children: [
          IconSquare(i, brownOf(c)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(t), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(c), height: 1.5)),
            ]),
          ),
          trailing ?? FwdIcon(color: softInk(c)),
        ]),
      ),
    );

// =============================================================== what is pinned on top of «درر»

/// On top of «درر»: what the developer pinned (a quote, or a word of his, with his line above it);
/// when he pinned nothing, nothing.
class PinnedCard extends StatelessWidget {
  const PinnedCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Cloud.I, DurarStore.I]),
      builder: (context, _) {
        final c = Cloud.I;
        final pin = c.pin;
        final brown = brownOf(context);
        // nothing pinned: nothing stands over the quotes («درّة اليوم» was taken out of this page, 2027-01-01)
        if (pin == null) return const SizedBox.shrink();
        Durra? d;
        const label = 'مثبّت';
        final note = '${pin['note'] ?? ''}', own = '${pin['text'] ?? ''}';
        final id = '${pin['id'] ?? ''}';
        if (id.isNotEmpty) {
          for (final x in DurarStore.I.all) {
            if (x.cid == id) d = x;
          }
        }
        if (d == null && own.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [brown.withValues(alpha: isDark(context) ? 0.22 : 0.12), brown.withValues(alpha: 0.03)],
              ),
              border: Border.all(color: brown.withValues(alpha: 0.18)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Sf.push_pin_rounded, size: 16, color: brown),
                const SizedBox(width: 6),
                Text(tr(label), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                const Spacer(),
                if (d != null) Flexible(child: Text(d.by, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: softInk(context)))),
                // the developer takes down what he pinned from the card itself (asked 2026-12-31)
                if (c.isDev)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        await c.devPin();
                        if (context.mounted) toast(context, tr('أُلغي التثبيت.'));
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                        child: Text(tr('إلغاء التثبيت'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)),
                      ),
                    ),
                  ),
              ]),
              if (note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(note, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 21, height: 1.5, color: brown)),
                ),
              const SizedBox(height: 4),
              InkWell(
                onTap: d == null ? null : () => openDurraSource(context, d!),
                child: Text(d != null ? c.textOf(d) : own,
                    textDirection: TextDirection.rtl,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Scheherazade', fontSize: 19.5, height: 1.8)),
              ),
              if (d != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${d.title}${d.cite.isEmpty ? '' : '  ·  ${d.cite}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: softInk(context))),
                ),
            ]),
          ),
        );
      },
    );
  }
}

/// What the developer may do to a quote, added to its menu.
Future<void> devDurraMenu(BuildContext context, Durra d) async {
  final c = Cloud.I;
  final v = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Sf.edit_outlined), title: Text(tr('صحّح نص الدرّة')), onTap: () => Navigator.pop(ctx, 'edit')),
        if (d.cid.isNotEmpty && '${c.pin?['id'] ?? ''}' == d.cid)
          ListTile(leading: const Icon(Sf.push_pin_rounded), title: Text(tr('ألغِ تثبيتها من أعلى «درر»')), onTap: () => Navigator.pop(ctx, 'unpin'))
        else
          ListTile(leading: const Icon(Sf.push_pin_outlined), title: Text(tr('ثبّتها في أعلى «درر»')), onTap: () => Navigator.pop(ctx, 'pin')),
        ListTile(
            leading: Icon(c.isHidden(d) ? Sf.visibility_outlined : Sf.visibility_off_outlined),
            title: Text(tr(c.isHidden(d) ? 'أظهرها للناس' : 'أخفها عن الناس')),
            onTap: () => Navigator.pop(ctx, 'hide')),
      ]),
    ),
  );
  if (!context.mounted || v == null) return;
  if (d.cid.isEmpty) {
    toast(context, 'هذه الدرّة لم تُنشر للناس بعد.');
    return;
  }
  if (v == 'edit') {
    final t = await _askText(context, 'صحّح نص الدرّة', initial: c.textOf(d), lines: 5);
    if (t != null) {
      await c.devEdit(d, t);
      if (context.mounted) toast(context, 'حُفظ التصحيح، ويظهر تحتها «صحّحها المطوّر».');
    }
  } else if (v == 'unpin') {
    await c.devPin();
    if (context.mounted) toast(context, tr('أُلغي التثبيت.'));
  } else if (v == 'pin') {
    final n = await _askText(context, 'سطر فوقها (اختياري)', hint: 'كلمة قصيرة منك فوق الدرّة', lines: 2);
    if (n != null) {
      await c.devPin(d: d, note: n);
      if (context.mounted) toast(context, 'ثُبّتت في أعلى «درر».');
    }
  } else if (v == 'hide') {
    await c.devHide(d, !c.isHidden(d));
  }
}

// =============================================================== the collections

/// Puts a quote in one of his collections, or in a new one.
Future<void> addToCollection(BuildContext context, Durra d) async {
  final s = DurarStore.I;
  final v = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 6), child: Text(tr('أضفها إلى مجموعة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        for (final n in s.cols.keys)
          ListTile(
              leading: const Icon(Sf.folder_outlined),
              title: Text(n),
              subtitle: Text('${ar(s.cols[n]!.length)} ${tr('درّة')}'),
              trailing: s.cols[n]!.contains(d.id) ? const Icon(Sf.check_rounded, color: _green) : null,
              onTap: () => Navigator.pop(ctx, n)),
        ListTile(leading: const Icon(Sf.create_new_folder_outlined), title: Text(tr('مجموعة جديدة')), onTap: () => Navigator.pop(ctx, '+')),
      ]),
    ),
  );
  if (!context.mounted || v == null) return;
  var name = v;
  if (v == '+') {
    final n = await _askText(context, 'اسم المجموعة', hint: 'مثل: في الصبر');
    if (n == null || n.trim().isEmpty) return;
    name = n.trim();
  }
  s.colAdd(name, d);
  if (context.mounted) toast(context, 'أُضيفت إلى «$name»');
}

String _colText(String name, List<Durra> l) {
  final b = StringBuffer('$name\n\n');
  for (final d in l) {
    b.writeln(d.copyText);
    b.writeln();
  }
  b.write('من تطبيق تبيان القرآن');
  return b.toString();
}

Future<void> _colPdf(BuildContext context, String name, List<Durra> l) async {
  try {
    if (kIsWeb) throw 'web';
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskh-Regular.ttf'));
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: font, bold: font),
      footer: (c) => pw.Center(child: pw.Text('تبيان القرآن  •  ${c.pageNumber}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600))),
      build: (c) => [
        pw.Center(child: pw.Text(name, style: const pw.TextStyle(fontSize: 22))),
        pw.SizedBox(height: 16),
        for (final d in l)
          pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 14),
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400, width: 0.6), borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              if (d.ayah.isNotEmpty) pw.Text(d.ayah, style: const pw.TextStyle(fontSize: 14, lineSpacing: 6)),
              pw.Text(Cloud.I.textOf(d), style: const pw.TextStyle(fontSize: 13, lineSpacing: 6)),
              pw.SizedBox(height: 6),
              pw.Text('${d.title}${d.cite.isEmpty ? '' : ' (${d.cite})'}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
            ]),
          ),
      ],
    ));
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/durar_${DateTime.now().millisecondsSinceEpoch}.pdf');
    await f.writeAsBytes(await doc.save());
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')], subject: name);
  } catch (_) {
    // where a file cannot be made, the collection is shared as text
    await Share.share(_colText(name, l), subject: name);
  }
}

class CollectionsScreen extends StatelessWidget {
  const CollectionsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = DurarStore.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مجموعاتي'))),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          if (s.cols.isEmpty)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Text(tr('لا مجموعات بعد.\nافتح قائمة أي درّة (النقاط الثلاث) واختر «أضفها إلى مجموعة».'),
                  textAlign: TextAlign.center, style: TextStyle(color: softInk(context), height: 1.9)),
            ),
          for (final n in s.cols.keys)
            _tile(context, Sf.folder_outlined, n, '${ar(s.colOf(n).length)} ${tr('درّة')}',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CollectionScreen(name: n)))),
        ]),
      ),
    );
  }
}

class CollectionScreen extends StatelessWidget {
  final String name;
  const CollectionScreen({super.key, required this.name});
  @override
  Widget build(BuildContext context) {
    final s = DurarStore.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final l = s.colOf(name);
        return Scaffold(
          appBar: GlassAppBar(title: Text(name), actions: [
            BarIcon(tooltip: tr('احذف المجموعة'), icon: const Icon(Sf.delete_outline_rounded), onPressed: () {
              s.colDelete(name);
              Navigator.pop(context);
            }),
            const SizedBox(width: 4),
          ]),
          body: Column(children: [
            if (l.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(children: [
                  Expanded(child: SoftButton(label: tr('ملف PDF'), icon: Sf.picture_as_pdf_outlined, height: 46, onTap: () => _colPdf(context, name, l))),
                  const SizedBox(width: 10),
                  Expanded(child: SoftButton(label: tr('شاركها نصًّا'), icon: Sf.ios_share_rounded, soft: true, height: 46, onTap: () => Share.share(_colText(name, l), subject: name))),
                ]),
              ),
            Expanded(
              child: l.isEmpty
                  ? Center(child: Text(tr('المجموعة فارغة.'), style: TextStyle(color: softInk(context))))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 120),
                      itemCount: l.length,
                      itemBuilder: (c, i) => Dismissible(
                        key: ValueKey('$name${l[i].id}'),
                        direction: DismissDirection.endToStart,
                        background: Container(color: _red.withValues(alpha: 0.12), alignment: AlignmentDirectional.centerEnd, padding: const EdgeInsets.symmetric(horizontal: 20), child: const Icon(Sf.remove_circle_outline, color: _red)),
                        onDismissed: (_) => s.colRemove(name, l[i]),
                        child: DurraRow(l[i]),
                      ),
                    ),
            ),
          ]),
        );
      },
    );
  }
}

// =============================================================== the question of the week

/// At the top of the forum: the developer's question, in fine lettering; a press opens its answers.
class QowCard extends StatelessWidget {
  const QowCard({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Cloud.I,
      builder: (context, _) {
        final q = Cloud.I.qow;
        if (q == null) return const SizedBox.shrink();
        final brown = brownOf(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Pulse(
            low: 0.98,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QowScreen())),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [
                    const Color(0xFF3F5873).withValues(alpha: isDark(context) ? 0.30 : 0.13),
                    _green.withValues(alpha: isDark(context) ? 0.20 : 0.09),
                  ]),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('سؤال الأسبوع'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                      Text('${q['q']}', textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Ruqaa', fontSize: 24, height: 1.5)),
                      Text(tr('اضغط لتجيب باقتباس من الكتب'), style: TextStyle(fontSize: 12, color: softInk(context))),
                    ]),
                  ),
                  FwdIcon(color: softInk(context)),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class QowScreen extends StatelessWidget {
  const QowScreen({super.key});

  Future<void> _fromMine(BuildContext context, String qid, bool saved) async {
    final s = DurarStore.I;
    final l = s.all.where((d) => d.qw.isEmpty && !d.sample && (saved ? (d.saved || d.mine) : !d.mine)).take(80).toList();
    if (l.isEmpty) {
      toast(context, saved ? 'لا محفوظات عندك بعد.' : 'لا درر لغيرك بعد.');
      return;
    }
    final d = await showModalBottomSheet<Durra>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.75,
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(14), child: Text(tr('اختر الدرّة التي تجيب بها'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          Expanded(
            child: ListView(children: [
              for (final d in l)
                ListTile(
                  title: Text(Cloud.I.textOf(d), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Scheherazade', fontSize: 18, height: 1.7)),
                  subtitle: Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(ctx, d),
                ),
            ]),
          ),
        ]),
      ),
    );
    if (d == null || !context.mounted) return;
    if (s.all.any((x) => x.mine && x.qw == qid && x.text == d.text)) {
      toast(context, 'أجبت بهذه الدرّة من قبل.');
      return;
    }
    if (s.todayCount >= DurarStore.perDay) {
      toast(context, 'بلغت عشر درر اليوم. أكمل غدًا إن شاء الله.');
      return;
    }
    s.add(text: Cloud.I.textOf(d), book: d.book, title: d.title, author: d.author, cite: d.cite, page: d.page, ayah: d.ayah, g: d.g, qw: qid);
    toast(context, 'نُشر جوابك.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Cloud.I, DurarStore.I]),
      builder: (context, _) {
        final q = Cloud.I.qow;
        final brown = brownOf(context);
        if (q == null) {
          return Scaffold(appBar: GlassAppBar(title: Text(tr('سؤال الأسبوع'))), body: Center(child: Text(tr('لا سؤال هذا الأسبوع.'))));
        }
        final qid = '${q['id']}';
        final ans = DurarStore.I.all.where((d) => d.qw == qid && !Cloud.I.isHidden(d)).toList()..sort((a, b) => b.likes != a.likes ? b.likes.compareTo(a.likes) : b.at.compareTo(a.at));
        return Scaffold(
          appBar: GlassAppBar(title: Text(tr('سؤال الأسبوع'))),
          body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 120)), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 4),
              child: Text('${q['q']}', textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 30, height: 1.6, color: brown)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Text(tr('الجواب يكون اقتباسًا من الكتب، لا كلامًا من عندك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: softInk(context))),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SoftButton(
                  label: tr('اقتبس جوابًا من الكتب'),
                  icon: Sf.menu_book_outlined,
                  onTap: () {
                    DurarStore.I.answering = qid;
                    toast(context, 'افتح كتابًا وظلّل النص ثم اضغط علامة «درر»، فيُنشر جوابًا لهذا السؤال.');
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KutubScreen()));
                  }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(children: [
                Expanded(child: SoftButton(label: tr('من محفوظاتي'), icon: Sf.bookmark_border_rounded, soft: true, height: 46, onTap: () => _fromMine(context, qid, true))),
                const SizedBox(width: 10),
                Expanded(child: SoftButton(label: tr('من درر غيري'), icon: Sf.repeat_rounded, soft: true, height: 46, onTap: () => _fromMine(context, qid, false))),
              ]),
            ),
            _title(context, ans.isEmpty ? 'لا أجوبة بعد. كن أول من يجيب.' : 'الأجوبة'),
            for (final d in ans) DurraRow(d, key: ValueKey(d.id)),
          ]),
        );
      },
    );
  }
}

// =============================================================== a challenge between two friends

int _wordsIn(int a, int b) {
  final lay = MushafLayout.I, q = QuranData.I;
  if (!lay.ready) return 0;
  var n = 0;
  for (var p = q.ayahs[a].page; p <= q.ayahs[b].page && p <= lay.hafsPages.length; p++) {
    for (final l in lay.hafsPages[p - 1]) {
      if (l.kind != 'w') continue;
      for (final w in l.words) {
        if (!w.end && w.g >= a && w.g <= b) n++;
      }
    }
  }
  return n;
}

/// Recites a portion with the app's own recitation, up to three tries; the result goes by itself
/// when the last word is reached. Returns (percent, tries), or null when he gave up.
Future<(int, int)?> reciteChallenge(BuildContext context, int a, int b, String name) async {
  var tries = 0;
  (int, bool)? last;
  while (tries < 3) {
    final before = DateTime.now().millisecondsSinceEpoch;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.ayahs[a].page, fromG: a, toG: b, rangeName: name, autoStart: true)));
    if (!context.mounted) return null;
    final r = TasmeeScreen.lastResult;
    if (r == null || r.$3 < before || r.$1 + r.$2 == 0) {
      // he left without reciting: not counted as a try
      if (last == null) return null;
      break;
    }
    tries++;
    final total = math.max(_wordsIn(a, b), r.$1 + r.$2);
    last = ((100 * r.$1 / total).floor(), TasmeeScreen.lastDone);
    if (last.$2) break;
    if (tries >= 3) break;
    final again = await showModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('لم تبلغ آخر المقطع'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('نتيجتك الآن ${ar(last!.$1)}%. بقي لك ${ar(3 - tries)} من المحاولات، وتبدأ من أول المقطع.',
                textAlign: TextAlign.center, style: TextStyle(color: softInk(ctx), height: 1.7)),
            const SizedBox(height: 16),
            SoftButton(label: tr('أعد من البداية'), icon: Sf.refresh_rounded, onTap: () => Navigator.pop(ctx, true)),
            const SizedBox(height: 8),
            SoftButton(label: tr('أرسل هذه النتيجة'), soft: true, onTap: () => Navigator.pop(ctx, false)),
          ]),
        ),
      ),
    );
    if (again != true) break;
  }
  return last == null ? null : (last.$1, tries);
}

/// The outcome of a settled challenge, the two results side by side.
Future<void> _showOutcome(BuildContext context, String other, int mine, int his, String range) => showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final win = mine > his, tie = mine == his;
        Widget side(String n, int p, bool top) => Expanded(
              child: Column(children: [
                DurarAvatar(n, size: 54),
                const SizedBox(height: 6),
                Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${ar(p)}%', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: top ? _green : softInk(ctx))),
              ]),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr(tie ? 'تعادلتما' : (win ? 'فزت بالتحدي' : 'فاز صاحبك هذه المرة')), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: win ? _green : null)),
              Text(range, style: TextStyle(color: softInk(ctx), height: 1.8)),
              const SizedBox(height: 14),
              Row(children: [side(DurarStore.I.shownName, mine, mine >= his), side(other, his, his >= mine)]),
              const SizedBox(height: 18),
              SoftButton(label: tr('تم'), soft: true, onTap: () => Navigator.pop(ctx)),
            ]),
          ),
        );
      },
    );

/// «الإشعارات والتحديات»: what reached him, what he sent, and what was settled.
class NotifScreen extends StatefulWidget {
  const NotifScreen({super.key});
  @override
  State<NotifScreen> createState() => _NotifScreenState();
}

class _NotifScreenState extends State<NotifScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Cloud.I.init().then((_) => Cloud.I.inboxLoad(force: true));
  }

  Future<void> _accept(Map<String, dynamic> ch) async {
    if (_busy) return;
    final r = Map<String, dynamic>.from(ch['r'] as Map? ?? {});
    final a = (r['a'] as num?)?.toInt() ?? 0, b = (r['b'] as num?)?.toInt() ?? 0;
    if (b < a || b >= QuranData.I.ayahs.length) return;
    final res = await reciteChallenge(context, a, b, '${r['t'] ?? ''}');
    if (res == null || !mounted) return;
    setState(() => _busy = true);
    final err = await Cloud.I.chAnswer(ch, res.$1, res.$2);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      toast(context, err);
      return;
    }
    _showOutcome(context, '${ch['fn']}', res.$1, (ch['p'] as num?)?.toInt() ?? 0, '${r['t'] ?? ''}');
  }

  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    final soft = softInk(context);
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الإشعارات والتحديات')), actions: [
        BarIcon(tooltip: tr('تحديث'), icon: const Icon(Sf.refresh_rounded), onPressed: () => c.inboxLoad(force: true)),
        const SizedBox(width: 4),
      ]),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.signedIn) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr('ادخل بحسابك لتتحدى أصدقاءك وتصلك تحدياتهم.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.8)),
                  const SizedBox(height: 14),
                  SoftButton(label: tr('الدخول'), icon: Sf.person_outline_rounded, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen()))),
                ]),
              ),
            );
          }
          final inc = c.inbox.where((e) => e['k'] == 'ch').toList();
          final wait = c.chHist.where((e) => e['out'] == true && e['op'] == null).toList();
          final done = c.chHist.where((e) => e['op'] != null).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
            SoftButton(label: tr('تحدَّ صديقًا'), icon: Sf.sports_score_rounded, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChallengeNewScreen()))),
            const SizedBox(height: 10),
            Row(children: [
              _num(context, ar(c.chWon), 'فزت'),
              _num(context, ar(c.chLost), 'خسرت'),
              _num(context, ar(done.length - c.chWon - c.chLost), 'تعادل'),
            ]),
            _title(context, 'وصلك'),
            if (inc.isEmpty) Text(tr('لا تحديات جديدة.'), style: TextStyle(color: soft)),
            for (final ch in inc)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      DurarAvatar('${ch['fn']}', size: 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('تحدّاك ${ch['fn']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text('${(ch['r'] as Map?)?['t'] ?? ''}', style: TextStyle(color: brown, fontWeight: FontWeight.w700, height: 1.6)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Text(tr('تسمّعه بصوتك، ولك ثلاث محاولات. تظهر نتيجته بعد أن تسمّع أنت.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(flex: 3, child: SoftButton(label: tr('اقبل التحدي'), icon: Sf.mic_rounded, height: 46, onTap: () => _accept(ch))),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: SoftButton(label: tr('اعتذر'), soft: true, height: 46, onTap: () => c.inboxDrop(ch))),
                    ]),
                  ]),
                ),
              ),
            if (wait.isNotEmpty) _title(context, 'بانتظار صاحبك'),
            for (final h in wait) _hist(context, h),
            if (done.isNotEmpty) _title(context, 'تحدياتي السابقة'),
            for (final h in done) _hist(context, h),
          ]);
        },
      ),
    );
  }

  Widget _num(BuildContext context, String v, String l) => Expanded(
        child: Column(children: [
          Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(tr(l), style: TextStyle(fontSize: 12, color: softInk(context))),
        ]),
      );

  Widget _hist(BuildContext context, Map<String, dynamic> h) {
    final p = (h['p'] as num?)?.toInt() ?? 0, op = (h['op'] as num?)?.toInt();
    final col = op == null ? softInk(context) : (p > op ? _green : (p < op ? _red : softInk(context)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        onTap: op == null ? null : () => _showOutcome(context, '${h['n']}', p, op, '${h['r'] ?? ''}'),
        child: Row(children: [
          DurarAvatar('${h['n']}', size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${h['n']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${h['r'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context))),
            ]),
          ),
          Text(op == null ? 'نتيجتك ${ar(p)}%' : '${ar(p)}% • ${ar(op)}%', style: TextStyle(fontWeight: FontWeight.w800, color: col)),
        ]),
      ),
    );
  }
}

/// A new challenge: what to recite, and to whom it goes.
class ChallengeNewScreen extends StatefulWidget {
  const ChallengeNewScreen({super.key});
  @override
  State<ChallengeNewScreen> createState() => _ChallengeNewScreenState();
}

class _ChallengeNewScreenState extends State<ChallengeNewScreen> {
  final q = QuranData.I;
  int kind = 0; // 0 pages, 1 surah, 2 juz, 3 ayah to ayah
  late int page = UserStore.I.lastPage.clamp(1, 604);
  int pages = 1, surah = 1, juz = 30;
  late int fromG = q.pageAyahs[page].isEmpty ? 0 : q.pageAyahs[page].first, toG = fromG;
  final _find = TextEditingController();
  List<Map<String, dynamic>> found = [];
  Map<String, dynamic>? friend;
  bool busy = false;
  int sent = 0;

  @override
  void initState() {
    super.initState();
    Cloud.I.chSentToday().then((v) => mounted ? setState(() => sent = v) : null);
  }

  (int, int, String) get _range {
    switch (kind) {
      case 1:
        return (q.surahStart[surah], q.surahEndG(surah), 'سورة ${surahName(surah)}');
      case 2:
        final a = q.juzStartG[juz];
        final b = juz == 30 ? q.ayahs.length - 1 : q.juzStartG[juz + 1] - 1;
        return (a, b, 'الجزء ${ar(juz)}');
      case 3:
        final a = math.min(fromG, toG), b = math.max(fromG, toG);
        return (a, b, 'من ${surahName(q.ayahs[a].s)} ${ar(q.ayahs[a].a)} إلى ${surahName(q.ayahs[b].s)} ${ar(q.ayahs[b].a)}');
      default:
        final last = (page + pages - 1).clamp(1, 604);
        final ia = q.pageAyahs[page], ib = q.pageAyahs[last];
        final a = ia.isEmpty ? 0 : ia.first, b = ib.isEmpty ? a : ib.last;
        return (a, b, pages == 1 ? 'صفحة ${ar(page)} من ${surahName(q.ayahs[a].s)}' : '${ar(pages)} صفحات من ص ${ar(page)} (${surahName(q.ayahs[a].s)})');
    }
  }

  Future<int?> _wheel(String title, int count, int at, String Function(int) label) async {
    var v = at;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SizedBox(
        height: 320,
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w800))),
          Expanded(
            child: ListWheelScrollView.useDelegate(
              itemExtent: 40,
              controller: FixedExtentScrollController(initialItem: at),
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (i) => v = i,
              childDelegate: ListWheelChildBuilderDelegate(childCount: count, builder: (c, i) => Center(child: Text(label(i), style: const TextStyle(fontSize: 18)))),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: SoftButton(label: tr('تم'), onTap: () => Navigator.pop(ctx, true))),
        ]),
      ),
    );
    return ok == true ? v : null;
  }

  Future<void> _pickAyah(bool start) async {
    final g0 = start ? fromG : toG;
    final s = await _wheel(start ? 'من سورة' : 'إلى سورة', 114, q.ayahs[g0].s - 1, (i) => '${ar(i + 1)}. ${surahName(i + 1)}');
    if (s == null || !mounted) return;
    final a = await _wheel('الآية', q.surahCount[s + 1], 0, (i) => ar(i + 1));
    if (a == null || !mounted) return;
    setState(() {
      final g = q.surahStart[s + 1] + a;
      if (start) {
        fromG = g;
        if (toG < g) toG = g;
      } else {
        toG = g;
      }
    });
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    final r = await Cloud.I.findReaders(_find.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      found = r;
    });
    if (r.isEmpty) toast(context, 'لم يُعثر على أحد بهذا الرقم أو الاسم.');
  }

  Future<void> _go() async {
    final c = Cloud.I;
    if (!c.signedIn) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen()));
      return;
    }
    if (friend == null) {
      toast(context, 'اختر صديقك أولًا: اكتب رقمه أو اسمه ثم اضغط «ابحث».');
      return;
    }
    final (a, b, name) = _range;
    final res = await reciteChallenge(context, a, b, name);
    if (res == null || !mounted) return;
    setState(() => busy = true);
    final err = await c.chSend('${friend!['u']}', '${friend!['n']}', {'a': a, 'b': b, 't': name}, res.$1, res.$2);
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null) {
      toast(context, err);
      return;
    }
    toast(context, 'أُرسل التحدي إلى ${friend!['n']}. تظهر النتيجة حين يسمّع.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    final soft = softInk(context);
    final brown = brownOf(context);
    final limit = c.chLimitOf(c.uid);
    final left = limit - sent;
    final (_, __, name) = _range;
    Widget line(String t, String v, VoidCallback f) => InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Text(tr(t), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(v, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: brown)),
            ]),
          ),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('تحدٍّ جديد'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 120)), children: [
        LensTabs(items: const [(null, 'صفحات'), (null, 'سورة'), (null, 'جزء'), (null, 'آيات')], selected: kind, onChanged: (i) => setState(() => kind = i)),
        const SizedBox(height: 12),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            if (kind == 0) ...[
              line('من صفحة', ar(page), () async {
                final v = await _wheel('من صفحة', 604, page - 1, (i) => ar(i + 1));
                if (v != null) setState(() => page = v + 1);
              }),
              const Divider(height: 1, indent: 16, endIndent: 16),
              line('عدد الصفحات', ar(pages), () async {
                final v = await _wheel('عدد الصفحات', 20, pages - 1, (i) => ar(i + 1));
                if (v != null) setState(() => pages = v + 1);
              }),
            ],
            if (kind == 1)
              line('السورة', surahName(surah), () async {
                final v = await _wheel('السورة', 114, surah - 1, (i) => '${ar(i + 1)}. ${surahName(i + 1)}');
                if (v != null) setState(() => surah = v + 1);
              }),
            if (kind == 2)
              line('الجزء', ar(juz), () async {
                final v = await _wheel('الجزء', 30, juz - 1, (i) => ar(i + 1));
                if (v != null) setState(() => juz = v + 1);
              }),
            if (kind == 3) ...[
              line('من', '${surahName(q.ayahs[fromG].s)}: ${ar(q.ayahs[fromG].a)}', () => _pickAyah(true)),
              const Divider(height: 1, indent: 16, endIndent: 16),
              line('إلى', '${surahName(q.ayahs[toG].s)}: ${ar(q.ayahs[toG].a)}', () => _pickAyah(false)),
            ],
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 0), child: Text(name, style: TextStyle(color: brown, fontWeight: FontWeight.w700))),
        _title(context, 'إلى من؟'),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _find,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(hintText: tr('رقمه (7 أرقام) أو أول اسمه'), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 96, child: SoftButton(label: tr('ابحث'), height: 48, soft: true, onTap: _search)),
        ]),
        const SizedBox(height: 8),
        for (final f in found)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SoftCard(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              onTap: () => setState(() => friend = f),
              child: Row(children: [
                DurarAvatar('${f['n']}', size: 36),
                const SizedBox(width: 10),
                Expanded(child: Text('${f['n']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                if ((f['no'] as int) > 0) Text('${f['no']}', style: TextStyle(color: soft, fontSize: 12.5)),
                const SizedBox(width: 8),
                Icon(friend?['u'] == f['u'] ? Sf.check_circle_rounded : Sf.circle_outlined, color: friend?['u'] == f['u'] ? _green : soft),
              ]),
            ),
          ),
        const SizedBox(height: 14),
        if (left <= 0) ...[
          Text('بلغت حدّ اليوم (${ar(limit)} تحديات). تابع غدًا إن شاء الله.', textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.8)),
          const SizedBox(height: 10),
          SoftButton(
              label: tr('اطلب تحديات أكثر'),
              icon: Sf.add_circle_outline_rounded,
              soft: true,
              onTap: () async {
                final e = await c.chAskMore();
                if (context.mounted) toast(context, e ?? 'وصل طلبك إلى المطوّر.');
              }),
        ] else ...[
          SoftButton(label: busy ? tr('جارٍ…') : tr('سمِّع ثم أرسل التحدي'), icon: Sf.mic_rounded, onTap: busy ? null : _go),
          const SizedBox(height: 8),
          Text('تسمّع أنت أولًا، ثم يصل التحدي إلى صاحبك. بقي لك اليوم ${ar(left)} من ${ar(limit)}.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
        ],
      ]),
    );
  }
}

// =============================================================== the medals

class Medal {
  final String name, how;
  final IconData icon;
  final bool got;
  const Medal(this.name, this.how, this.icon, this.got);
}

List<Medal> medals() {
  final u = UseTime.I, c = Cloud.I, s = DurarStore.I, st = UserStore.I;
  final mine = s.all.where((d) => d.mine && !d.sample).length;
  final wins = ArenaMine.wins, streak = ArenaMine.streak;
  final kh = st.khatmaHist.length;
  return [
    Medal('أول الطريق', 'أتقن صفحة واحدة في ميدان الحفظ', Sf.flag_rounded, wins >= 1),
    Medal('سبعة أيام', 'أتقن صفحات الميدان 7 أيام متتالية', Sf.local_fire_department_rounded, streak >= 7),
    Medal('ثلاثون صفحة', 'أتقن 30 صفحة في الميدان', Sf.military_tech_rounded, wins >= 30),
    Medal('مئة صفحة', 'أتقن 100 صفحة في الميدان', Sf.workspace_premium_rounded, wins >= 100),
    Medal('فارس التحدي', 'افز في 10 تحديات مع أصدقائك', Sf.sports_score_rounded, c.chWon >= 10),
    Medal('لا يُغلب', 'افز في 50 تحديًا', Sf.emoji_events_rounded, c.chWon >= 50),
    Medal('المسمِّع', 'سمِّع 50 مرة', Sf.mic_rounded, u.ts >= 50),
    Medal('القارئ', 'اقرأ في المصحف 10 ساعات', Sf.menu_book_rounded, u.rd >= 36000),
    Medal('المستمع', 'استمع إلى التلاوة 10 ساعات', Sf.headphones_rounded, u.ls >= 36000),
    Medal('المواظب', 'افتح التطبيق 30 يومًا', Sf.calendar_month_rounded, u.days >= 30),
    Medal('جامع الدرر', 'انشر 20 درّة', Sf.auto_stories_rounded, mine >= 20),
    Medal('الخاتم', 'أتمّ ختمة كاملة', Sf.verified_rounded, kh >= 1),
  ];
}

class MedalsScreen extends StatelessWidget {
  const MedalsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l = medals();
    final got = l.where((m) => m.got).length;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الأوسمة'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 120)), children: [
        Text('نلت ${ar(got)} من ${ar(l.length)}', textAlign: TextAlign.center, style: TextStyle(color: softInk(context), fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        // on a narrow phone a card keeps the height its words need
        LayoutBuilder(builder: (context, b) {
          final w = (b.maxWidth - 10) / 2;
          return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: w / math.max(w / 1.05, 152),
          children: [
            for (final m in l)
              SoftCard(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: m.got ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE9C46A), Color(0xFFB8862F)]) : null,
                      color: m.got ? null : softInk(context).withValues(alpha: 0.12),
                    ),
                    child: Icon(m.icon, size: 30, color: m.got ? Colors.white : softInk(context).withValues(alpha: 0.55)),
                  ),
                  const SizedBox(height: 8),
                  Text(tr(m.name), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: m.got ? null : softInk(context))),
                  Text(tr(m.how), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: softInk(context), height: 1.5)),
                ]),
              ),
          ],
        );
        }),
      ]),
    );
  }
}

/// On his own page: his number of seven digits, and the doors to his medals, challenges and collections.
class MyStrip extends StatelessWidget {
  const MyStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    Widget chip(IconData i, String t, VoidCallback f) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Pulse(
            low: 0.95,
            child: Material(
              color: brown.withValues(alpha: 0.09),
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: f,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(i, size: 17, color: brown),
                    const SizedBox(width: 6),
                    Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: brown)),
                  ]),
                ),
              ),
            ),
          ),
        );
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ListenableBuilder(
      listenable: Cloud.I,
      builder: (context, _) {
        final no = Cloud.I.myNo;
        return SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 0, 8, 8), children: [
            if (no > 0)
              chip(Sf.copy_rounded, 'رقمي $no', () {
                Clipboard.setData(ClipboardData(text: '$no'));
                toast(context, 'نُسخ رقمك. أرسله لصديقك ليتحداك به.');
              }),
            chip(Sf.sports_score_rounded, tr('تحدياتي'), () => go(const NotifScreen())),
            chip(Sf.military_tech_rounded, '${tr('الأوسمة')} ${ar(medals().where((m) => m.got).length)}', () => go(const MedalsScreen())),
            chip(Sf.folder_outlined, tr('مجموعاتي'), () => go(const CollectionsScreen())),
          ]),
        );
      },
    );
  }
}

// =============================================================== the developer's tools for «درر»

/// The pictures the readers sent for their accounts, waiting to be accepted or refused.
class FaceReviewScreen extends StatefulWidget {
  const FaceReviewScreen({super.key});
  @override
  State<FaceReviewScreen> createState() => _FaceReviewScreenState();
}

class _FaceReviewScreenState extends State<FaceReviewScreen> {
  List<Map<String, dynamic>>? _l;

  @override
  void initState() {
    super.initState();
    Cloud.I.faceReqs().then((v) {
      if (mounted) setState(() => _l = v);
    });
    _loadReady();
  }

  /// The ready words of refusing, his to change (kept on this phone); what he has not changed is the app's own.
  static const _ready0 = [
    'الصورة فيها ذوات أرواح (إنسان أو حيوان). اختر منظرًا أو زخرفة أو كتابة.',
    'الصورة غير لائقة بحساب في تطبيق للقرآن.',
    'الصورة غير واضحة. اختر صورة أوضح.',
    'الصورة فيها إعلان أو شعار جهة.',
  ];
  List<String> _ready = [..._ready0];

  Future<void> _loadReady() async {
    try {
      final l = (await SharedPreferences.getInstance()).getStringList('faceWhy');
      if (l != null && mounted) setState(() => _ready = l);
    } catch (_) {}
  }

  Future<void> _saveReady() async {
    try {
      await (await SharedPreferences.getInstance()).setStringList('faceWhy', _ready);
    } catch (_) {}
  }

  /// One ready word written anew or changed.
  Future<String?> _write(String was) async {
    final c = TextEditingController(text: was);
    final v = await showDialog<String>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text(tr(was.isEmpty ? 'تعليق جاهز جديد' : 'عدّل التعليق')),
        content: TextField(controller: c, autofocus: true, minLines: 2, maxLines: 4, maxLength: 200, decoration: const InputDecoration(counterText: '')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(x, c.text.trim()), child: Text(tr('احفظ'))),
        ],
      ),
    );
    return v;
  }

  /// «رفض»: with a word for its owner (one of the ready ones, or his own), or with none.
  Future<void> _refuse(Map<String, dynamic> r) async {
    final c = TextEditingController();
    final why = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (x) => StatefulBuilder(
        builder: (x, setS) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(x).bottom + 16),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('لماذا تُرفض الصورة؟'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(tr('يصل تعليقك إلى صاحبها في الإشعارات. اضغط تعليقًا جاهزًا لترسله، واضغط مطوّلًا لتعدّله أو تحذفه.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(x))),
              const SizedBox(height: 8),
              for (final q in _ready)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Sf.forum_outlined, size: 20),
                  title: Text(q, style: const TextStyle(fontSize: 14.5, height: 1.6)),
                  onTap: () => Navigator.pop(x, q),
                  onLongPress: () async {
                    final v = await _write(q);
                    if (v == null) return;
                    setS(() => v.isEmpty ? _ready.remove(q) : _ready[_ready.indexOf(q)] = v);
                    _saveReady();
                  },
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                    onPressed: () async {
                      final v = await _write('');
                      if (v == null || v.isEmpty) return;
                      setS(() => _ready.add(v));
                      _saveReady();
                    },
                    icon: const Icon(Sf.add_rounded, size: 18),
                    label: Text(tr('أضف تعليقًا جاهزًا'), style: const TextStyle(fontWeight: FontWeight.w800))),
              ),
              TextField(controller: c, minLines: 1, maxLines: 4, maxLength: 200, decoration: InputDecoration(hintText: tr('أو اكتب تعليقك'), counterText: '')),
              const SizedBox(height: 10),
              SoftButton(label: tr('ارفض وأرسل التعليق'), icon: Sf.send_rounded, height: 46, onTap: () => Navigator.pop(x, c.text.trim().isEmpty ? '-' : c.text.trim())),
              TextButton(onPressed: () => Navigator.pop(x, '-'), child: Text(tr('ارفض بلا تعليق'), style: TextStyle(color: softInk(x), fontWeight: FontWeight.w700))),
            ]),
          ),
        ),
      ),
    );
    if (why == null || !mounted) return;
    await _judge(r, false, why: why == '-' ? '' : why);
  }

  /// The picture large, to see what is in it before judging.
  void _large(Map<String, dynamic> r) {
    try {
      final b = base64Decode('${r['p']}');
      showDialog<void>(
        context: context,
        builder: (x) => GestureDetector(
          onTap: () => Navigator.pop(x),
          child: Center(child: Padding(padding: const EdgeInsets.all(20), child: ClipRRect(borderRadius: BorderRadius.circular(24), child: Image.memory(b, fit: BoxFit.contain)))),
        ),
      );
    } catch (_) {}
  }

  Future<void> _judge(Map<String, dynamic> r, bool ok, {String why = ''}) async {
    final done = await Cloud.I.faceJudge(r, ok, why: why);
    if (!mounted) return;
    if (!done) {
      toast(context, 'تعذّر الحفظ. تأكد من الاتصال.');
      return;
    }
    setState(() => _l!.remove(r));
    toast(context, ok ? 'قُبلت الصورة، وتظهر للناس' : (why.isEmpty ? 'رُفضت الصورة' : 'رُفضت الصورة، ووصل تعليقك إلى صاحبها'));
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مراجعة الصور'))),
      body: !Cloud.I.can('face')
          ? Center(child: Text(tr('هذه الخانة للمطوّر ومن أذن له.')))
          : l == null
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
              : l.isEmpty
                  ? Center(child: Text(tr('لا صور تنتظر المراجعة.'), style: TextStyle(color: softInk(context))))
                  : ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
                      for (final r in l)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SoftCard(
                            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                            child: Row(children: [
                              ClipOval(
                                child: Builder(builder: (_) {
                                  try {
                                    return GestureDetector(onTap: () => _large(r), child: Image.memory(base64Decode('${r['p']}'), width: 76, height: 76, fit: BoxFit.cover));
                                  } catch (_) {
                                    return const SizedBox(width: 76, height: 76);
                                  }
                                }),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  InkWell(
                                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: '${r['n']}'))),
                                    child: Text('${r['n']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(children: [
                                    Expanded(child: SoftButton(label: tr('قبول'), icon: Sf.check_rounded, height: 42, onTap: () => _judge(r, true))),
                                    const SizedBox(width: 8),
                                    Expanded(child: SoftButton(label: tr('رفض'), icon: Sf.close_rounded, height: 42, soft: true, onTap: () => _refuse(r))),
                                  ]),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                    ]),
    );
  }
}

class DevToolsScreen extends StatelessWidget {
  const DevToolsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('درر والتحديات'))),
        body: !c.isDev
            ? Center(child: Text(tr('هذه الخانة لحساب المطوّر وحده.')))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
                _tile(context, Sf.push_pin_outlined, 'ثبّت كلمة منك في أعلى «درر»', c.pin == null ? 'لا شيء مثبّت الآن' : 'مثبّت الآن • اضغط لتغييره أو إزالته', () async {
                  final t = await _askText(context, 'كلمتك المثبّتة', initial: '${c.pin?['text'] ?? ''}', hint: 'اتركها فارغة لإزالة المثبّت', lines: 4);
                  if (t == null) return;
                  if (t.trim().isEmpty) {
                    await c.devPin();
                    return;
                  }
                  if (!context.mounted) return;
                  final n = await _askText(context, 'سطر فوقها (اختياري)', lines: 2);
                  await c.devPin(text: t, note: n ?? '');
                }),
                _tile(context, Sf.help_outline_rounded, 'سؤال الأسبوع', c.qow == null ? 'لا سؤال الآن' : '${c.qow!['q']}', () async {
                  final t = await _askText(context, 'سؤال الأسبوع', initial: '${c.qow?['q'] ?? ''}', hint: 'اتركه فارغًا لإغلاقه', lines: 3);
                  if (t != null) await c.devQow(t);
                }),
                _tile(context, Sf.image_outlined, 'خلفيات المشاهدة للجميع', '${ar(c.wbg.length)} خلفية • أضف صورة أو فيديو يراه كل من يفتح «المشاهدة»', () => go(const WatchBgDevScreen())),
                _tile(context, Sf.account_circle_outlined, 'مراجعة الصور', 'صور الحسابات التي تنتظر القبول', () => go(const FaceReviewScreen())),
                _tile(context, Sf.sports_score_rounded, 'طلبات التحديات', 'من طلب تحديات أكثر', () => go(const ChRequestsScreen())),
                _tile(context, Sf.speed_rounded, 'حدّ التحديات اليومي للجميع', '${ar(c.chMax)} في اليوم', () async {
                  final t = await _askText(context, 'حدّ التحديات اليومي للجميع', initial: '${c.chMax}');
                  final n = int.tryParse((t ?? '').trim());
                  if (n != null && n >= 0 && n <= 500) await c.chSetMax(n);
                }),
                _tile(context, Sf.person_search_outlined, 'حدّ شخص بعينه', 'ابحث برقمه أو اسمه ثم أعطه', () => go(const _GrantFind())),
                _tile(context, Sf.campaign_outlined, 'سجل الإعلانات', '${ar(c.annLog.length)} إعلان', () => go(const _AnnLog())),
                _tile(context, Sf.history_rounded, 'سجل الإجراءات', 'ما عدّلته وثبّتّه وأعطيته', () => go(const _ActLog())),
                _tile(context, Sf.query_stats_rounded, 'إحصائيات درر', 'الأكثر إعجابًا، والكتب، والأنشط', () => go(const _DurarStats())),
              ]),
      ),
    );
  }
}

Future<void> _grantSheet(BuildContext context, String who, String name) async {
  final c = Cloud.I;
  final week = DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch;
  final day = DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch;
  final v = await showModalBottomSheet<(int?, int)>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 6), child: Text('حدّ $name', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        for (final o in <(String, int?, int)>[
          ('15 اليوم فقط', 15, day),
          ('20 اليوم فقط', 20, day),
          ('20 في اليوم هذا الأسبوع', 20, week),
          ('30 في اليوم هذا الأسبوع', 30, week),
          ('20 في اليوم دائمًا', 20, 0),
          ('30 في اليوم دائمًا', 30, 0),
          ('50 في اليوم دائمًا', 50, 0),
          ('أعده إلى الحدّ العام', null, 0),
        ])
          ListTile(title: Text(o.$1), onTap: () => Navigator.pop(ctx, (o.$2, o.$3))),
      ]),
    ),
  );
  if (v == null) return;
  await c.chGrant(who, name, v.$1, until: v.$2);
  if (context.mounted) toast(context, 'تم.');
}

class ChRequestsScreen extends StatelessWidget {
  const ChRequestsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('طلبات التحديات'))),
      body: StreamBuilder(
        stream: c.reportsStream(),
        builder: (context, sn) {
          final docs = [
            for (final d in sn.data?.docs ?? const [])
              if (d.data()['type'] == 'chreq' && !c.chArchived('${d.data()['from']}')) d
          ];
          if (docs.isEmpty) return Center(child: Text(tr('لا طلبات.'), style: TextStyle(color: softInk(context))));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 120), children: [
            for (final d in docs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Builder(builder: (context) {
                  final m = d.data();
                  final who = '${m['from']}', name = '${m['fromName'] ?? 'قارئ'}';
                  return SoftCard(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      InkWell(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: name))),
                        child: Row(children: [
                          DurarAvatar(name, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              Text('يطلب تحديات أكثر • حدّه الآن ${ar(c.chLimitOf(who))}', style: TextStyle(fontSize: 12.5, color: softInk(context))),
                            ]),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                            child: SoftButton(
                                label: tr('أعطه'),
                                height: 44,
                                onTap: () async {
                                  await _grantSheet(context, who, name);
                                  await c.dropReport(d.id);
                                })),
                        const SizedBox(width: 6),
                        Expanded(child: SoftButton(label: tr('ردّ عليه'), soft: true, height: 44, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: who, name: name))))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: SoftButton(
                                label: tr('أرشفه'),
                                soft: true,
                                height: 44,
                                onTap: () async {
                                  await c.chArchive(who, true);
                                  await c.dropReport(d.id);
                                })),
                      ]),
                    ]),
                  );
                }),
              ),
          ]);
        },
      ),
    );
  }
}

class _GrantFind extends StatefulWidget {
  const _GrantFind();
  @override
  State<_GrantFind> createState() => _GrantFindState();
}

class _GrantFindState extends State<_GrantFind> {
  final _t = TextEditingController();
  List<Map<String, dynamic>> found = [];
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    final per = c.config['chPer'] as Map? ?? const {};
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('حدّ شخص بعينه'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 120)), children: [
        Row(children: [
          Expanded(child: TextField(controller: _t, decoration: InputDecoration(hintText: tr('رقمه (7 أرقام) أو أول اسمه'), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))))),
          const SizedBox(width: 8),
          SizedBox(
              width: 96,
              child: SoftButton(
                  label: tr('ابحث'),
                  height: 48,
                  soft: true,
                  onTap: () async {
                    final r = await c.findReaders(_t.text);
                    if (mounted) setState(() => found = r);
                  })),
        ]),
        const SizedBox(height: 10),
        for (final f in found) _tile(context, Sf.person_outline_rounded, '${f['n']}', 'حدّه الآن ${ar(c.chLimitOf('${f['u']}'))}', () => _grantSheet(context, '${f['u']}', '${f['n']}').then((_) => mounted ? setState(() {}) : null)),
        if (per.isNotEmpty) _title(context, 'من لهم حدّ خاص'),
        for (final e in per.entries)
          _tile(context, Sf.verified_user_outlined, '${(e.value as Map)['name'] ?? e.key}', '${ar(((e.value as Map)['n'] as num?)?.toInt() ?? 0)} في اليوم',
              () => _grantSheet(context, '${e.key}', '${(e.value as Map)['name'] ?? ''}').then((_) => mounted ? setState(() {}) : null)),
      ]),
    );
  }
}

String _when(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
}

class _ActLog extends StatelessWidget {
  const _ActLog();
  @override
  Widget build(BuildContext context) {
    final l = Cloud.I.devLog.reversed.toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('سجل الإجراءات'))),
      body: l.isEmpty
          ? Center(child: Text(tr('لا شيء بعد.'), style: TextStyle(color: softInk(context))))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
              for (final e in l) ListTile(dense: true, leading: const Icon(Sf.chevron_left_rounded), title: Text('${e['t']}'), subtitle: Text(_when((e['at'] as num?)?.toInt() ?? 0))),
            ]),
    );
  }
}

class _AnnLog extends StatefulWidget {
  const _AnnLog();
  @override
  State<_AnnLog> createState() => _AnnLogState();
}

class _AnnLogState extends State<_AnnLog> {
  Map<String, int> opens = {};
  @override
  void initState() {
    super.initState();
    Cloud.I.noticeOpens().then((v) => mounted ? setState(() => opens = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    final l = c.annLog.reversed.toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('سجل الإعلانات'))),
      body: l.isEmpty
          ? Center(child: Text(tr('لم ترسل إعلانًا بعد.'), style: TextStyle(color: softInk(context))))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                child: Text(tr('عدد من رآه يُحسب من آخر ثلاثة أيام، ويصل مع كتابة كل قارئ اليومية.'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ),
              for (final e in l)
                _tile(context, Sf.campaign_outlined, '${e['t']}', '${_when((e['at'] as num?)?.toInt() ?? 0)}  •  رآه ${ar(opens['${e['id']}'] ?? 0)}', () async {
                  await c.announce('${e['t']}');
                  if (context.mounted) toast(context, 'أُعيد إرساله إعلانًا للجميع.');
                }, trailing: Icon(Sf.replay_rounded, color: softInk(context))),
            ]),
    );
  }
}

class _DurarStats extends StatelessWidget {
  const _DurarStats();
  @override
  Widget build(BuildContext context) {
    final all = DurarStore.I.all.where((d) => !d.sample && d.cid.isNotEmpty).toList();
    final liked = [...all]..sort((a, b) => b.likes.compareTo(a.likes));
    final books = <String, int>{}, people = <String, int>{};
    final week = DateTime.now().millisecondsSinceEpoch - 7 * 86400000;
    for (final d in all) {
      books[d.title] = (books[d.title] ?? 0) + 1;
      if (d.at > week) people[d.by] = (people[d.by] ?? 0) + 1;
    }
    List<MapEntry<String, int>> top(Map<String, int> m) => (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(6).toList();
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [Expanded(child: Text(a, maxLines: 1, overflow: TextOverflow.ellipsis)), Text(b, style: const TextStyle(fontWeight: FontWeight.w800))]),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('إحصائيات درر'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 120)), children: [
        Text('من ${ar(all.length)} درّة على هذا الجوال، بلا قراءة جديدة من الخادم.', style: TextStyle(fontSize: 12.5, color: softInk(context))),
        _title(context, 'أكثر الدرر إعجابًا'),
        for (final d in liked.take(6)) row('${d.by}: ${d.text}', ar(d.likes)),
        _title(context, 'أكثر الكتب اقتباسًا'),
        for (final e in top(books)) row(e.key, ar(e.value)),
        _title(context, 'أنشط الأعضاء هذا الأسبوع'),
        for (final e in top(people)) row(e.key, ar(e.value)),
      ]),
    );
  }
}
