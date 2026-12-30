import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../services/settings.dart';
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'reader.dart';
import '../data/kutub.dart';
import 'kutub.dart';
import '../data/tafsir.dart';
import 'library.dart' show openTafsirLeaf;

/// «ملاحظاتي»: every note he wrote on an ayah, in the order of the mushaf.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  String q = '';

  @override
  void initState() {
    super.initState();
    Kutub.I.load();
  }

  /// Notes written on the pages of the library's books.
  Widget _bookNotes() {
    return ListenableBuilder(
      listenable: Kutub.I,
      builder: (context, _) {
        final all = Kutub.I.notes.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
        if (all.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Text(tr('لا ملاحظات على الكتب بعد.\nافتح كتابًا من «كتب أهل العلم» واضغط زر الملاحظة أعلى الصفحة.'),
                  textAlign: TextAlign.center, style: const TextStyle(height: 1.9, fontSize: 15)),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
          itemCount: all.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (c, i) {
            final parts = all[i].key.split('|');
            final id = parts.first;
            final page = int.tryParse(parts.last) ?? 0;
            return Material(
              color: Theme.of(context).cardColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.black.withValues(alpha: 0.07))),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  if (openTafsirLeaf(context, id, page)) return;
                  final b = await Kutub.I.open(id);
                  if (b == null || !context.mounted) {
                    if (context.mounted) toast(context, tr('الكتاب غير محمَّل. حمّله من «كتب أهل العلم»'));
                    return;
                  }
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: id, book: b, start: page)));
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                          child: Text('${id.startsWith('tf_') ? TafsirService.I.byId(id.substring(3)).name : Kutub.I.info(id)?.title ?? id} • ${tr('صفحة')} ${ar(page + 1)}',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: kEmerald, fontSize: 13.5))),
                      IconButton(
                        tooltip: tr('حذف الملاحظة'),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Sf.delete_outline_rounded, size: 20),
                        onPressed: () => Kutub.I.setNote(id, page, ''),
                      ),
                    ]),
                    Text(all[i].value, style: const TextStyle(height: 1.7, fontSize: 14.5)),
                  ]),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
      appBar: GlassAppBar(title: Text(tr('ملاحظاتي')), bottom: GlassTabs([tr('على الآيات'), tr('على الكتب')])),
      body: TabBarView(children: [ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final all = UserStore.I.notes.keys.toList()..sort();
          final nq = q.trim();
          final gs = [
            for (final g in all)
              if (nq.isEmpty || UserStore.I.notes[g]!.contains(nq) || surahName(QuranData.I.ayahs[g].s).contains(nq)) g
          ];
          if (all.isEmpty) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  tr('لا ملاحظات بعد.\nاضغط مطوّلًا على أي آية في المصحف، ثم اختر «كتابة ملاحظة» لتكتب فائدة أو تأمّلًا.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.9, fontSize: 15),
                ),
              ),
            );
          }
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: InputDecoration(
                  hintText: tr('ابحث في ملاحظاتك أو باسم السورة'),
                  prefixIcon: const Icon(Sf.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('${ar(gs.length)} من ${ar(all.length)}', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                itemCount: gs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (c, i) {
                  final g = gs[i];
                  final ay = QuranData.I.ayahs[g];
                  return Material(
                    color: Theme.of(context).cardColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.black.withValues(alpha: 0.07))),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => MushafScreen.open(context, ay.page, flashG: g),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(ay.ref, style: const TextStyle(fontWeight: FontWeight.w800, color: kEmerald, fontSize: 13.5))),
                            IconButton(
                              tooltip: tr('حذف الملاحظة'),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Sf.delete_outline_rounded, size: 20),
                              onPressed: () => UserStore.I.setNote(g, ''),
                            ),
                          ]),
                          Text(ay.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(fontFamily: quranFont(), fontSize: 18, height: 1.9)),
                          const SizedBox(height: 6),
                          Text(UserStore.I.notes[g]!, style: const TextStyle(height: 1.7, fontSize: 14.5)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      ),
      _bookNotes(),
      ]),
      ),
    );
  }
}

/// «اختبار أول الآية»: the first words of an ayah are shown and he completes it from memory.
class FirstWordsScreen extends StatefulWidget {
  const FirstWordsScreen({super.key});
  @override
  State<FirstWordsScreen> createState() => _FirstWordsScreenState();
}

class _FirstWordsScreenState extends State<FirstWordsScreen> {
  int? juz; // null: a surah
  int surah = 67;
  int count = 10;
  List<int> qs = [];
  int at = 0, right = 0;
  bool shown = false, started = false;
  final wrong = <int>[];

  void _start() {
    final q = QuranData.I;
    final pool = <int>[
      for (final a in q.ayahs)
        // an ayah of two words or fewer has nothing left to complete
        if ((juz != null ? a.juz == juz : a.s == surah) && a.text.trim().split(RegExp(r'\s+')).length > 3) a.g
    ]..shuffle(Random());
    setState(() {
      qs = pool.take(count).toList();
      at = 0;
      right = 0;
      shown = false;
      wrong.clear();
      started = true;
    });
  }

  void _answer(bool ok) {
    if (ok) {
      right++;
    } else {
      wrong.add(qs[at]);
      HapticFeedback.lightImpact();
    }
    setState(() {
      at++;
      shown = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    Widget body;
    if (!started) {
      Widget cap(String t) => Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: brownOf(context))),
          );
      body = ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
        TestHead(look: kLookFirst, line: tr('يظهر لك أول الآية، وتكملها أنت من حفظك، ثم تكشفها لتتأكد.')),
        const SizedBox(height: 18),
        cap(tr('من أين تُسأل')),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LensTabs(
              items: [(null, tr('سورة')), (null, tr('جزء'))],
              selected: juz == null ? 0 : 1,
              onChanged: (i) => setState(() => juz = i == 1 ? (juz ?? 30) : null),
            ),
            const SizedBox(height: 4),
            if (juz == null)
              GlassPick<int>(
                wide: true,
                value: surah,
                items: [for (var i = 1; i <= 114; i++) (i, '${ar(i)}. ${surahName(i)}')],
                onChanged: (v) => setState(() => surah = v),
              )
            else
              GlassPick<int>(
                wide: true,
                value: juz!,
                items: [for (var j = 1; j <= 30; j++) (j, 'الجزء ${ar(j)}')],
                onChanged: (v) => setState(() => juz = v),
              ),
          ]),
        ),
        const SizedBox(height: 18),
        cap(tr('عدد الأسئلة')),
        Pills<int>(values: const [5, 10, 20, 30], selected: count, label: (n) => ar(n), onChanged: (n) => setState(() => count = n)),
        const SizedBox(height: 24),
        SoftButton(label: tr('ابدأ الاختبار'), icon: Sf.play_arrow_rounded, onTap: _start),
      ]);
    } else if (qs.isEmpty) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('لا آيات تكفي هنا للاختبار.')),
          TextButton(onPressed: () => setState(() => started = false), child: Text(tr('اختر غيرها'))),
        ]),
      );
    } else if (at >= qs.length) {
      final pct = (right * 100 / qs.length).round();
      body = ListView(padding: EdgeInsets.fromLTRB(18, 18, 18, barRoom(context) + 20), children: [
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 120,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: pct >= 80 ? kEmerald : kGoldDeep, width: 5)),
            child: Text('${ar(pct)}٪', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 12),
        Center(child: Text('عرفتَ ${ar(right)} من ${ar(qs.length)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        const SizedBox(height: 16),
        if (wrong.isNotEmpty) Text(tr('راجع هذه الآيات:'), style: TextStyle(fontWeight: FontWeight.w800)),
        for (final g in wrong)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(q.ayahs[g].text,
                maxLines: 2, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 18, height: 1.9)),
            subtitle: Text(q.ayahs[g].ref),
            trailing: const FwdIcon(),
            onTap: () => MushafScreen.open(context, q.ayahs[g].page, flashG: g),
          ),
        const SizedBox(height: 14),
        FilledButton(onPressed: _start, child: Text(tr('اختبار جديد'))),
        TextButton(onPressed: () => setState(() => started = false), child: Text(tr('غيّر السورة أو الجزء'))),
      ]);
    } else {
      final ay = q.ayahs[qs[at]];
      final ws = ay.text.trim().split(RegExp(r'\s+'));
      final head = ws.take(ws.length > 6 ? 3 : 2).join(' ');
      final style = TextStyle(fontFamily: quranFont(), fontSize: 26, height: 2.1);
      body = Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
        child: Column(children: [
          LinearProgressIndicator(
              value: at / qs.length, minHeight: 6, borderRadius: BorderRadius.circular(6), color: kLookFirst.tone, backgroundColor: kLookFirst.tone.withValues(alpha: 0.16)),
          const SizedBox(height: 8),
          Row(children: [
            Text('${ar(at + 1)} / ${ar(qs.length)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(shown ? ay.ref : 'سورة ${surahName(ay.s)}', style: TextStyle(color: Theme.of(context).hintColor)),
          ]),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: const Color(0xFFF3EAE0), borderRadius: BorderRadius.circular(22)),
                  child: shown
                      ? Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '$head ', style: const TextStyle(color: kEmerald)),
                            TextSpan(text: ws.skip(ws.length > 6 ? 3 : 2).join(' ')),
                          ]),
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          style: style.copyWith(color: const Color(0xFF1C1810)),
                        )
                      : Text('$head …', textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: style.copyWith(color: const Color(0xFF1C1810))),
                ),
              ),
            ),
          ),
          if (!shown)
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                  onPressed: () => setState(() => shown = true), icon: const Icon(Sf.visibility_rounded), label: Text(tr('أكملتُها، اكشف الآية'))),
            )
          else
            Row(children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                      onPressed: () => _answer(false), icon: const Icon(Sf.close_rounded, color: Color(0xFFC62828)), label: Text(tr('لم أعرفها'))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(onPressed: () => _answer(true), icon: const Icon(Sf.check_rounded), label: Text(tr('عرفتُها'))),
                ),
              ),
            ]),
        ]),
      );
    }
    return Scaffold(appBar: GlassAppBar(title: Text(tr('اختبار أول الآية'))), body: body);
  }
}

/// A timer for a sitting of reading or memorising. It rings once when the time is up.
class ReadTimer extends ChangeNotifier {
  ReadTimer._();
  static final ReadTimer I = ReadTimer._();
  DateTime? end;
  int minutes = 0;
  bool done = false;
  Timer? _t;

  bool get running => end != null;
  Duration get left => end == null ? Duration.zero : end!.difference(DateTime.now());

  void start(int m) {
    minutes = m;
    done = false;
    end = DateTime.now().add(Duration(minutes: m));
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left.inSeconds <= 0) {
        stop();
        done = true;
        HapticFeedback.heavyImpact();
        AudioCtl.I.chime('stop');
      }
      notifyListeners();
    });
    notifyListeners();
  }

  void stop() {
    _t?.cancel();
    end = null;
    notifyListeners();
  }

  String get label {
    final s = left.inSeconds.clamp(0, 86400);
    return '${ar(s ~/ 60)}:${ar((s % 60) ~/ 10)}${ar(s % 10)}';
  }
}

Future<void> showReadTimer(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => ListenableBuilder(
      listenable: ReadTimer.I,
      builder: (c, _) {
        final t = ReadTimer.I;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('مؤقّت القراءة'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if (t.running) ...[
                Text(t.label, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: kEmerald)),
                Text('من ${ar(t.minutes)} دقيقة', style: TextStyle(color: Theme.of(c).hintColor)),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: t.stop, icon: const Icon(Sf.stop_rounded), label: Text(tr('أوقف المؤقّت'))),
              ] else ...[
                Text(t.done ? tr('انتهى الوقت. تقبّل الله منك.') : 'اختر مدة الجلسة، ويرنّ التطبيق عند نهايتها ما دام مفتوحًا.',
                    textAlign: TextAlign.center, style: const TextStyle(height: 1.8)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  for (final m in [5, 10, 15, 20, 30, 45, 60])
                    ActionChip(label: Text('${ar(m)} دقيقة'), onPressed: () => t.start(m)),
                ]),
              ],
            ]),
          ),
        );
      },
    ),
  );
}
