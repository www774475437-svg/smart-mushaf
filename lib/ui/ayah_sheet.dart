import 'dart:async';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/services.dart';
import '../services/share.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/ask.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../services/tts.dart';
import 'ask.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'durar.dart' show publishDurra;
import 'settings_screen.dart';
import 'tasmee.dart';
import 'reciter_sheet.dart';
import 'repeat_sheet.dart';
import 'reciters_screen.dart';
import 'share_image.dart';

const List<Color> kFasilColors = [Color(0xFFB3352E), Color(0xFFC9A227), Color(0xFF3F8F3A), Color(0xFF2F68C4)];
const List<String> kFasilNames = ['الأحمر', 'الأصفر', 'الأخضر', 'الأزرق'];

Color _sheetBg(BuildContext c) => isDark(c) ? const Color(0xFF060608) : const Color(0xFFF2F2F7);

/// The faces on the sheet are a little see-through, as on every sheet of the app.
Color _cardBg(BuildContext c) => Theme.of(c).colorScheme.surface.withValues(alpha: isDark(c) ? 0.55 : 0.84);

Future<void> showAyahSheet(BuildContext context, int g) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    // on the app's own crystal, as every sheet of it
    showDragHandle: true,
    builder: (_) => AyahSheet(g: g),
  );
}

class _Title extends StatelessWidget {
  final String t;
  const _Title(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 18, 6, 10),
        child: Text(t, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      );
}

/// A soft rounded card button used across the sheet.
class _Tile extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  const _Tile({required this.child, this.onTap, this.onLongPress, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 16)});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardBg(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class AyahSheet extends StatefulWidget {
  final int g;
  const AyahSheet({super.key, required this.g});
  @override
  State<AyahSheet> createState() => _AyahSheetState();
}

class _AyahSheetState extends State<AyahSheet> {
  late int g;
  late Future<String> tf;

  @override
  void initState() {
    super.initState();
    g = widget.g;
    tf = TafsirService.I.get(AppSettings.I.tafsirId, g);
  }

  Ayah get ay => QuranData.I.ayahs[g];
  String get refText => '[سورة ${surahName(ay.s)}: ${ar(ay.a)}]';

  void _copy(String text, String msg) {
    Clipboard.setData(ClipboardData(text: text));
    toast(context, msg);
  }

  void _play(int toG, {bool cont = false}) {
    AudioCtl.I.playRange(g, toG, continueAfter: cont);
    Navigator.pop(context);
  }

  void _playTo() {
    final q = QuranData.I;
    final pageEnd = q.pageAyahs[ay.page].where((x) => q.ayahs[x].s == ay.s).fold<int>(g, (a, b) => b > a ? b : a);
    final surahEnd = q.surahEndG(ay.s);
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) => Scaffold(
        backgroundColor: _sheetBg(ctx),
        appBar: GlassAppBar(backgroundColor: _sheetBg(ctx), title: Text(tr('تشغيل إلى'))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Material(
              color: _cardBg(ctx),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    title: Text(tr('هذه الآية فقط')),
                    trailing: Text('${surahName(ay.s)}: ${ay.a}', style: const TextStyle(color: kGoldDeep)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _play(g);
                    },
                  ),
                  const Divider(height: 1, indent: 16),
                  ListTile(
                    title: Text(tr('نهاية الصفحة')),
                    trailing: Text('الصفحة ${ay.page}', style: const TextStyle(color: kGoldDeep)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _play(pageEnd);
                    },
                  ),
                  const Divider(height: 1, indent: 16),
                  ListTile(
                    title: Text(tr('نهاية السورة')),
                    trailing: Text(surahName(ay.s), style: const TextStyle(color: kGoldDeep)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _play(surahEnd);
                    },
                  ),
                  const Divider(height: 1, indent: 16),
                  ListTile(
                    title: Text(tr('تشغيل مستمر')),
                    trailing: const Text('∞', style: TextStyle(color: kGoldDeep, fontSize: 22)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _play(surahEnd, cont: true);
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(6, 18, 6, 8),
              child: Text(tr('أو اختر الآية التي تقف عندها'), style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            Material(
              color: _cardBg(ctx),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var x = g; x <= surahEnd && x < g + 300; x++) ...[
                    if (x > g) const Divider(height: 1, indent: 16),
                    ListTile(
                      title: Text('${surahName(ay.s)}: ${q.ayahs[x].a}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(q.ayahs[x].text,
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: TextStyle(fontFamily: quranFont(), fontSize: 18, color: kGoldDeep, height: 1.9)),
                      trailing: Text('${q.ayahs[x].page}', style: const TextStyle(color: Colors.grey)),
                      onTap: () {
                        Navigator.pop(ctx);
                        _play(x);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ));
  }

  void _openLibrary() {
    Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => LibraryScreen(g: g)));
  }

  Future<void> _editNote() async {
    final c = TextEditingController(text: UserStore.I.notes[g] ?? '');
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => GlassDialog(
        title: Text('ملاحظة على ${ay.ref}', style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: c,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          decoration: InputDecoration(hintText: tr('اكتب فائدة أو تدبّرًا…'), border: OutlineInputBorder()),
        ),
        actions: [
          if (UserStore.I.notes.containsKey(g))
            TextButton(onPressed: () => Navigator.pop(ctx, ''), child: Text(tr('حذف'), style: TextStyle(color: Colors.red))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('حفظ'))),
        ],
      ),
    );
    if (res != null) {
      UserStore.I.setNote(g, res);
      if (mounted) toast(context, res.trim().isEmpty ? 'حُذفت الملاحظة' : 'حُفظت الملاحظة');
    }
  }

  void _more() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: _sheetBg(context),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Material(
              color: _cardBg(ctx),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Sf.record_voice_over_rounded, color: kGoldDeep),
                    title: Text(tr('سمِّع هذه الصفحة')),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: ay.page)));
                    },
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: const Icon(Sf.sticky_note_2_outlined, color: kGoldDeep),
                    title: Text(UserStore.I.notes.containsKey(g) ? tr('تعديل الملاحظة') : 'كتابة ملاحظة'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _editNote();
                    },
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: const Icon(Sf.image_outlined, color: kGoldDeep),
                    title: Text(tr('مشاركة الآية كصورة')),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareImageScreen(g: g)));
                    },
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: const Icon(Sf.repeat_one_rounded, color: kGoldDeep),
                    title: Text(tr('كرّر الآية للحفظ')),
                    subtitle: Text('عدد التكرار من الإعدادات: ${ar(AppSettings.I.repeatAyah)}'),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (AppSettings.I.repeatAyah < 2) AppSettings.I.repeatAyah = 3;
                      AudioCtl.I.playRange(g, g, forceAyah: true);
                      Navigator.pop(context);
                    },
                  ),
                  if (kUnfinishedOn) const Divider(height: 1, indent: 56),
                  if (kUnfinishedOn) ListTile(
                    leading: const Icon(Sf.lightbulb_outline_rounded, color: kGoldDeep),
                    title: Text(tr('اسأل الذكاء الاصطناعي')),
                    onTap: () {
                      Navigator.pop(ctx);
                      showSoon(context);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _fawasil() {
    final q = QuranData.I;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: _sheetBg(context),
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: UserStore.I,
          builder: (ctx, _) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Center(child: Text(tr('الفواصل'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18))),
              const SizedBox(height: 4),
              Center(child: Text(tr('اضغط على اللون لتضع فاصله عند هذه الآية'), style: TextStyle(fontSize: 12.5))),
              const SizedBox(height: 12),
              Material(
                color: _cardBg(ctx),
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: Icon(UserStore.I.fawasil[i] != null ? Sf.bookmark_rounded : Sf.bookmark_border_rounded,
                            color: kFasilColors[i], size: 30),
                        title: Text(kFasilNames[i]),
                        subtitle: UserStore.I.fawasil[i] == null
                            ? null
                            : Text(
                                '${_date(UserStore.I.fawasil[i]![1])}  ${surahName(q.ayahs[UserStore.I.fawasil[i]![0]].s)}: ${q.ayahs[UserStore.I.fawasil[i]![0]].a}',
                                style: const TextStyle(color: kGoldDeep)),
                        trailing: UserStore.I.fawasil[i] == null
                            ? null
                            : IconButton(
                                icon: const Icon(Sf.close_rounded, size: 20),
                                onPressed: () => UserStore.I.setFasil(i, null),
                              ),
                        onTap: () {
                          UserStore.I.setFasil(i, g);
                          toast(context, 'وُضع الفاصل ${kFasilNames[i]} عند ${ay.ref}');
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _date(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}/${d.year % 100}';
  }

  @override
  Widget build(BuildContext context) {
    final green = Theme.of(context).colorScheme.primary;
    return OneSheet(
      initial: 0.5,
      builder: (ctx, sc) => ListenableBuilder(
          listenable: Listenable.merge([UserStore.I, Reciters.I]),
          builder: (context, _) {
            final st = UserStore.I;
            final q = QuranData.I;
            final cur = st.highlights[g];
            // the first set marker (to show like a summary)
            int? firstColor;
            for (var i = 0; i < 4; i++) {
              if (st.fawasil[i] != null) {
                firstColor = i;
                break;
              }
            }
            return ListView(
              controller: sc,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _more,
                      child: Text(tr('المزيد'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 15)),
                    ),
                    Expanded(
                      child: Text('${surahName(ay.s)}: ${ay.a}',
                          textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: CircleAvatar(
                        radius: 15,
                        backgroundColor: Colors.grey.withValues(alpha: 0.22),
                        child: const Icon(Sf.close_rounded, size: 18, color: kGoldDeep),
                      ),
                    ),
                  ],
                ),
                if (st.notes[g] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _Tile(
                      onTap: _editNote,
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        const Icon(Sf.sticky_note_2_outlined, size: 20, color: kGoldDeep),
                        const SizedBox(width: 8),
                        Expanded(child: Text(st.notes[g]!, style: const TextStyle(height: 1.6))),
                      ]),
                    ),
                  ),
                const _Title('الفواصل'),
                Row(
                  children: [
                    Expanded(
                      child: _Tile(
                        onTap: _fawasil,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Icon(firstColor != null ? Sf.bookmark_rounded : Sf.bookmark_border_rounded,
                                color: kFasilColors[firstColor ?? 0], size: 28),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(kFasilNames[firstColor ?? 0], style: const TextStyle(fontWeight: FontWeight.w600)),
                                  Text(
                                      firstColor == null
                                          ? tr('ضع فاصلًا هنا')
                                          : '${surahName(q.ayahs[st.fawasil[firstColor]![0]].s)}: ${q.ayahs[st.fawasil[firstColor]![0]].a}',
                                      style: const TextStyle(color: kGoldDeep, fontSize: 13)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Tile(
                        onTap: _fawasil,
                        child: Row(
                          children: [
                            Icon(Sf.format_list_bulleted_rounded, color: green),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(tr('الكل'),
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16)),
                            ),
                            const FwdIcon(color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const _Title('التلاوة'),
                Row(
                  children: [
                    Expanded(
                      child: _Tile(
                        onTap: () => _play(q.surahEndG(ay.s), cont: true),
                        child: Row(children: [
                          Icon(Sf.play_arrow_rounded, color: green, size: 28),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(tr('تشغيل'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Tile(
                        onTap: _playTo,
                        child: Row(children: [
                          Icon(Sf.play_arrow_rounded, color: green, size: 28),
                          const SizedBox(width: 8),
                          // a little smaller where the phone is narrow or the language long, never past the edge
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(tr('تشغيل إلى'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16)),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const FwdIcon(color: Colors.grey),
                        ]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _Tile(
                  onTap: () => showReciterSheet(context, page: ay.page),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(children: [
                    Icon(Sf.mic_none_rounded, color: green),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(Reciters.I.current.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16)),
                    ),
                    const FwdIcon(color: Colors.grey),
                  ]),
                ),
                const SizedBox(height: 10),
                // the repeating of this ayah, its page or its surah in the reciter's voice (asked 2026-12-31)
                _Tile(
                  onTap: () => showRepeatSheet(context, g: g),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(children: [
                    Icon(Sf.repeat_rounded, color: green),
                    const SizedBox(width: 10),
                    Expanded(child: Text(tr('تكرار الآية أو الصفحة أو السورة'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16))),
                    const FwdIcon(color: Colors.grey),
                  ]),
                ),
                const _Title('التفسير'),
                _Tile(
                  onTap: _openLibrary,
                  child: FutureBuilder<String>(
                    future: tf,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
                      }
                      final t = snap.hasError ? tr('افتح المكتبة لقراءة التفاسير') : (snap.data ?? '');
                      final long = t.length > 1400;
                      String name = '';
                      for (final x in shownTafsirs(all: true)) {
                        if (x.id == AppSettings.I.tafsirId) name = x.title;
                      }
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (name.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(name, style: const TextStyle(color: kGoldDeep, fontSize: 14, fontWeight: FontWeight.w700)),
                          ),
                        Text(long ? '${t.substring(0, 1400)} …' : t, style: const TextStyle(fontSize: 16, height: 1.8)),
                        if (long)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(tr('عرض المزيد'), style: TextStyle(color: green, fontWeight: FontWeight.w700, fontSize: 14.5)),
                          ),
                      ]);
                    },
                  ),
                ),
                for (final x in shownTafsirs().where((e) => e.id != AppSettings.I.tafsirId).take(2)) ...[
                  const SizedBox(height: 10),
                  _TafsirPeek(key: ValueKey('${x.id}:$g'), t: x, g: g, onOpen: _openLibrary),
                ],
                const SizedBox(height: 10),
                _Tile(
                  onTap: _openLibrary,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(children: [
                    Icon(Sf.local_library_rounded, color: green),
                    const SizedBox(width: 10),
                    Expanded(child: Text(tr('كل التفاسير'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16))),
                    const FwdIcon(color: Colors.grey),
                  ]),
                ),
                const SizedBox(height: 10),
                _Tile(
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TafsirsScreen()));
                    if (mounted) setState(() {});
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(children: [
                    Icon(Sf.add_circle_outline_rounded, color: green),
                    const SizedBox(width: 10),
                    Expanded(child: Text(tr('أضف تفسيرًا آخر'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16))),
                  ]),
                ),
                // the assistant, asked about this very ayah: it answers from the tafsir he reads
                if (!AskStore.I.hide) ...[
                  const SizedBox(height: 10),
                  _Tile(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AskScreen(g: ay.g, first: tr('ما معنى هذه الآية؟')))),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    child: Row(children: [
                      const Icon(Sf.question_answer_rounded, color: kAskTone),
                      const SizedBox(width: 10),
                      Flexible(child: Text(tr('اسأل تبيان عن هذه الآية'), style: const TextStyle(color: kAskTone, fontWeight: FontWeight.w600, fontSize: 16))),
                      const SizedBox(width: 8),
                      const AskTrialChip(),
                    ]),
                  ),
                ],
                const _Title('المشاركة'),
                _Tile(
                  onTap: () => openChroma(context, surah: ay.s, ayah: ay.a),
                  child: Row(children: [
                    Icon(Sf.movie_creation_rounded, color: green),
                    const SizedBox(width: 10),
                    Expanded(child: Text(tr('اصنع مقطع فيديو من هذه الآية'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16))),
                    const FwdIcon(color: Colors.grey),
                  ]),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _Tile(
                        onTap: () => _copy('﴿${ay.text}﴾ $refText', 'نُسخت الآية'),
                        onLongPress: () => _copy('﴿${q.clean[g]}﴾ [سورة ${surahName(ay.s)}: ${ay.a}]', 'نُسخت بلا تشكيل'),
                        child: Icon(Sf.copy_rounded, color: green),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Tile(
                        onTap: () => _copy('﴿${q.clean[g]}﴾ [سورة ${surahName(ay.s)}: ${ay.a}]', 'نُسخت بلا تشكيل'),
                        child: Icon(Sf.text_fields_rounded, color: green),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _Tile(
                        onTap: () => Share.share('﴿${ay.text}﴾ $refText'),
                        onLongPress: () =>
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareImageScreen(g: g))),
                        child: Row(children: [
                          Icon(Sf.ios_share_rounded, color: green),
                          const SizedBox(width: 10),
                          Text(tr('مشاركة'), style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16)),
                          const Spacer(),
                          const FwdIcon(color: Colors.grey),
                        ]),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(6, 6, 6, 0),
                  child: Text(tr('نسخ • نسخ بلا تشكيل • مشاركة (اضغط مطولًا للمشاركة كصورة)'), style: TextStyle(fontSize: 11.5, color: Colors.grey)),
                ),
                const _Title('التمييز'),
                _Tile(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      GestureDetector(
                        onTap: () => st.setHighlight(g, null),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: cur == null ? green : Colors.grey, width: cur == null ? 2.5 : 1.2),
                          ),
                          child: Icon(Sf.block_rounded, size: 20, color: Colors.grey.withValues(alpha: 0.7)),
                        ),
                      ),
                      for (var i = 0; i < kHighlightColors.length; i++)
                        GestureDetector(
                          onTap: () => st.setHighlight(g, i),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: kHighlightColors[i],
                              border: Border.all(color: cur == i ? green : Colors.transparent, width: 2.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
      ),
    );
  }
}

List<String> _ids(String k) => AppSettings.I.textOf(k).split('\n').where((e) => e.isNotEmpty).toList();

/// The tafsirs in the order he arranged them; the hidden ones are left out unless [all].
/// التفسير الميسر stands first until he puts another in its place.
List<TafsirSource> shownTafsirs({bool all = false}) {
  final st = AppSettings.I;
  if (st.textOf('tafDef2').isEmpty) {
    // this list is asked for while pages are being drawn: the writing is done just after
    scheduleMicrotask(() {
      if (st.textOf('tafDef2').isNotEmpty) return;
      st.setText('tafDef2', '1');
      if (st.tafsirId != 'muyassar') st.tafsirId = 'muyassar';
    });
  }
  final order = _ids('tafOrder');
  final hidden = _ids('tafHide').toSet();
  final act = [...TafsirService.I.active];
  final base = {for (var i = 0; i < act.length; i++) act[i].id: i};
  int ix(TafsirSource t) {
    if (t.id == st.tafsirId) return -1;
    final i = order.indexOf(t.id);
    return i < 0 ? 1000 + base[t.id]! : i;
  }

  act.sort((a, b) => ix(a).compareTo(ix(b)));
  return all ? act : act.where((t) => t.id == st.tafsirId || !hidden.contains(t.id)).toList();
}

void hideTafsir(String id, bool hide) {
  final h = _ids('tafHide');
  h.remove(id);
  if (hide) h.add(id);
  AppSettings.I.setText('tafHide', h.join('\n'));
}

/// Arrange the tafsirs: drag to order them, hide one, or add more.
Future<void> showTafsirOrder(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final list = shownTafsirs(all: true);
        final hidden = _ids('tafHide').toSet();
        final green = Theme.of(ctx).colorScheme.primary;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                child: Row(children: [
                  Expanded(child: Text(tr('ترتيب التفاسير'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('تم'))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                child: Text(tr('اسحب التفسير من علامة الخطوط لتقدّمه أو تؤخّره. الأول يظهر تحت الآية. وعلامة العين تخفيه أو تظهره.'),
                    style: TextStyle(fontSize: 12.5, height: 1.6, color: Theme.of(ctx).hintColor)),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  itemCount: list.length,
                  onReorder: (o, n) {
                    if (n > o) n--;
                    final t = list.removeAt(o);
                    list.insert(n, t);
                    AppSettings.I.setText('tafOrder', list.map((e) => e.id).join('\n'));
                    // the first that is not hidden is the one shown under the ayah
                    final first = list.firstWhere((e) => !hidden.contains(e.id), orElse: () => list.first);
                    AppSettings.I.tafsirId = first.id;
                    set(() {});
                  },
                  itemBuilder: (c, i) {
                    final t = list[i];
                    final off = hidden.contains(t.id);
                    final first = t.id == AppSettings.I.tafsirId;
                    return ListTile(
                      key: ValueKey(t.id),
                      leading: ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(6), child: Icon(Sf.drag_handle_rounded))),
                      title: Text(t.title, style: TextStyle(fontWeight: FontWeight.w600, color: off ? Theme.of(c).hintColor : null)),
                      subtitle: first ? Text(tr('الأول'), style: TextStyle(color: green, fontSize: 12, fontWeight: FontWeight.w700)) : null,
                      trailing: first
                          ? null
                          : IconButton(
                              tooltip: tr(off ? 'أظهره' : 'أخفه'),
                              icon: Icon(off ? Sf.visibility_off_outlined : Sf.visibility_outlined, color: off ? null : green),
                              onPressed: () {
                                hideTafsir(t.id, !off);
                                set(() {});
                              },
                            ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  onPressed: () async {
                    await Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const TafsirsScreen()));
                    set(() {});
                  },
                  icon: const Icon(Sf.library_add_rounded),
                  label: Text(tr('أضف تفسيرًا آخر')),
                ),
              ),
            ]),
          ),
        );
      }),
    );

/// «المكتبة»: every tafsir of the ayah, one under the other.
class LibraryScreen extends StatefulWidget {
  final int g;
  const LibraryScreen({super.key, required this.g});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late int g;
  double scale = 1;

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
    g = widget.g;
  }

  String _asbabPick = '';

  @override
  void dispose() {
    Tts.I.stop();
    super.dispose();
  }

  void _move(int d) {
    final n = g + d;
    if (n < 0 || n > 6235) return;
    Tts.I.stop();
    _asbabPick = '';
    setState(() => g = n);
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final ay = q.ayahs[g];
    final green = Theme.of(context).colorScheme.primary;
    final ref = '[سورة ${surahName(ay.s)}: ${ar(ay.a)}]';
    final order = shownTafsirs();
    return Scaffold(
      backgroundColor: _sheetBg(context),
      appBar: GlassAppBar(backgroundColor: _sheetBg(context), title: Text(tr('المكتبة'))),
      body: SingleChildScrollView(
        key: ValueKey(g),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            // the mushaf's own letters with the colours of tajweed, as everywhere an ayah is shown
            child: MushafAyah(g, size: 23, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context)),
          ),
          if (q.asbab[g] != null) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(6, 10, 6, 6),
              child: Text(tr('سبب النزول — الصحيح المسند (مقبل الوادعي)'), style: TextStyle(color: kGoldDeep, fontSize: 15)),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: _cardBg(context), borderRadius: BorderRadius.circular(16)),
              child: SelectableText(q.asbab[g]!,
                  onSelectionChanged: (sel, _) {
                    final t = q.asbab[g]!;
                    if (sel.isValid && !sel.isCollapsed && sel.end <= t.length) _asbabPick = t.substring(sel.start, sel.end);
                  },
                  style: TextStyle(fontSize: 17 * scale, height: 1.9)),
            ),
            if (kDurarOn)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () {
                    final whole = q.asbab[g]!;
                    final text = _asbabPick.trim().isNotEmpty ? _asbabPick : (whole.length <= 600 ? whole : '');
                    if (text.isEmpty) {
                      toast(context, tr('النص طويل. ظلّل المقطع الذي تريده أولًا: اضغط عليه مطوّلًا ثم اسحب.'));
                      return;
                    }
                    publishDurra(context,
                        text: text,
                        book: 'asbab',
                        title: tr('الصحيح المسند من أسباب النزول'),
                        author: 'مقبل بن هادي الوادعي',
                        cite: ref.replaceAll('[', '').replaceAll(']', ''),
                        page: ay.page,
                        ayah: q.clean[g],
                        g: g);
                  },
                  icon: const Icon(Sf.auto_stories_outlined, size: 18),
                  label: Text(tr('انشرها في «درر»')),
                ),
              ),
          ],
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () async {
                await showTafsirOrder(context);
                if (mounted) setState(() {});
              },
              icon: const Icon(Sf.tune_rounded, size: 18),
              label: Text(tr('رتّب التفاسير')),
            ),
          ),
          for (final t in order)
            _TafsirBlock(key: ValueKey('${t.id}:$g:${AppSettings.I.tafsirId}'), t: t, g: g, scale: scale, refText: ref, onChanged: () => setState(() {})),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TafsirsScreen()));
                if (mounted) setState(() {});
              },
              icon: const Icon(Sf.library_add_rounded),
              label: Text(tr('أضف تفاسير أخرى أو تفسيرًا بلغة أخرى')),
            ),
          ),
          if ((q.similar[g] ?? const <int>[]).isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(6, 18, 6, 6),
              child: Text(tr('آيات متشابهة'), style: TextStyle(color: kGoldDeep, fontSize: 15)),
            ),
            Material(
              color: _cardBg(context),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final o in q.similar[g]!)
                    ListTile(
                      title: Text(q.ayahs[o].text, style: TextStyle(fontFamily: quranFont(), fontSize: 18, height: 1.9)),
                      subtitle: Text(q.ayahs[o].ref, style: const TextStyle(color: kGoldDeep)),
                      onTap: () => setState(() => g = o),
                    ),
                ],
              ),
            ),
          ],
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: tr('حجم الخط'),
                onPressed: () => setState(() => scale = scale >= 1.4 ? 0.9 : scale + 0.15),
                icon: Icon(Sf.format_size_rounded, color: green),
              ),
              _navBtn(Sf.chevron_right_rounded, () => _move(-1)),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
                  child: Text('${surahName(ay.s)}: ${ay.a}', style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 16)),
                ),
              ),
              const SizedBox(width: 8),
              _navBtn(Sf.chevron_left_rounded, () => _move(1)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navBtn(IconData i, VoidCallback f) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 50,
          height: 44,
          decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
          child: Icon(i, color: Theme.of(context).colorScheme.primary),
        ),
      );
}

class _TafsirBlock extends StatefulWidget {
  final TafsirSource t;
  final int g;
  final double scale;
  final String refText;
  final VoidCallback? onChanged;
  const _TafsirBlock({super.key, required this.t, required this.g, required this.scale, required this.refText, this.onChanged});
  @override
  State<_TafsirBlock> createState() => _TafsirBlockState();
}

class _TafsirBlockState extends State<_TafsirBlock> {
  late Future<String> f;
  bool open = false;

  /// The words he marked in this tafsir, kept for «درر».
  String _picked = '';

  void _durra(String whole) {
    final ay = QuranData.I.ayahs[widget.g];
    // a short tafsir goes whole; of a long one he marks the part he wants
    final text = _picked.trim().isNotEmpty ? _picked : (whole.length <= 600 ? whole : '');
    if (text.isEmpty) {
      toast(context, tr('التفسير طويل. ظلّل المقطع الذي تريده أولًا: اضغط عليه مطوّلًا ثم اسحب.'));
      return;
    }
    publishDurra(context,
        text: text,
        book: 'tafsir:${widget.t.id}',
        title: widget.t.title,
        author: widget.t.author,
        cite: widget.refText.replaceAll('[', '').replaceAll(']', ''),
        page: ay.page,
        ayah: QuranData.I.clean[widget.g],
        g: widget.g);
  }

  Widget _act(IconData icon, String label, VoidCallback onTap) {
    final green = Theme.of(context).colorScheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: green, size: 22),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11, color: green, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    f = TafsirService.I.get(widget.t.id, widget.g);
    // a long tafsir opens at its beginning, with «المزيد» under it
    open = false;
  }

  @override
  Widget build(BuildContext context) {
    final green = Theme.of(context).colorScheme.primary;
    return FutureBuilder<String>(
      future: f,
      builder: (context, snap) {
        final text = snap.data ?? '';
        final long = text.length > 420;
        final shown = (!open && long) ? '${text.substring(0, 420)} …' : text;
        final first = widget.t.id == AppSettings.I.tafsirId;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 18, 6, 6),
              child: Row(
                children: [
                  Container(width: 4, height: 18, decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(widget.t.title,
                          style: const TextStyle(color: kGoldDeep, fontSize: 16, fontWeight: FontWeight.w700))),
                  if (first)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: green.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                      child: Text(tr('الأول'), style: TextStyle(color: green, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: _cardBg(context), borderRadius: BorderRadius.circular(16)),
              child: snap.connectionState != ConnectionState.done
                  ? const LinearProgressIndicator()
                  : snap.hasError
                      ? Text(tr('هذا التفسير يحتاج إلى الإنترنت.'))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SelectableText(shown,
                                onSelectionChanged: (sel, _) {
                                  if (sel.isValid && !sel.isCollapsed && sel.end <= shown.length) _picked = shown.substring(sel.start, sel.end);
                                },
                                textDirection: widget.t.rtl ? TextDirection.rtl : TextDirection.ltr,
                                textAlign: widget.t.rtl ? TextAlign.right : TextAlign.left,
                                style: TextStyle(fontFamily: fontFor(widget.t.lang, AppSettings.I.tafsirFont), fontSize: AppSettings.I.bookFont * widget.scale, height: 1.9)),
                            if (long)
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton(
                                  onPressed: () => setState(() => open = !open),
                                  child: Text(tr(open ? 'أقل' : 'المزيد'), style: TextStyle(color: green, fontWeight: FontWeight.w800, fontSize: 15)),
                                ),
                              ),
                            const Divider(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                if (kDurarOn && widget.t.lang == 'ar') _act(Sf.auto_stories_outlined, 'درر', () => _durra(stripTashkeel(text))),
                                _act(Sf.copy_rounded, 'نسخ', () {
                                  Clipboard.setData(ClipboardData(text: '${widget.t.title} ${widget.refText}:\n${stripTashkeel(text)}'));
                                  toast(context, tr('نُسخ التفسير'));
                                }),
                                _act(Sf.ios_share_rounded, 'مشاركة', () {
                                  Share.share(
                                      '﴿${QuranData.I.clean[widget.g]}﴾ ${widget.refText}\n\n${widget.t.title}:\n${stripTashkeel(text)}');
                                }),
                                _act(Sf.image_outlined, 'صورة', () {
                                  Navigator.of(context).push(MaterialPageRoute(
                                      builder: (_) => ShareImageScreen(g: widget.g, tafsir: stripTashkeel(text), tafsirName: widget.t.title)));
                                }),
                                if (!first)
                                  _act(Sf.push_pin_outlined, 'الأول', () {
                                    AppSettings.I.tafsirId = widget.t.id;
                                    toast(context, 'صار ${widget.t.title} هو التفسير الأول');
                                    widget.onChanged?.call();
                                  }),
                                if (!first)
                                  _act(Sf.visibility_off_outlined, 'إخفاء', () {
                                    hideTafsir(widget.t.id, true);
                                    toast(context, 'أُخفي ${widget.t.title}. تعيده من «رتّب التفاسير».');
                                    widget.onChanged?.call();
                                  }),
                              ],
                            ),
                          ],
                        ),
            ),
          ],
        );
      },
    );
  }
}

/// In the sheet of an ayah: the name of a further tafsir and its first three lines, then «عرض المزيد».
class _TafsirPeek extends StatefulWidget {
  final TafsirSource t;
  final int g;
  final VoidCallback onOpen;
  const _TafsirPeek({super.key, required this.t, required this.g, required this.onOpen});
  @override
  State<_TafsirPeek> createState() => _TafsirPeekState();
}

class _TafsirPeekState extends State<_TafsirPeek> {
  late final Future<String> f = TafsirService.I.get(widget.t.id, widget.g);
  @override
  Widget build(BuildContext context) {
    final tone = Theme.of(context).colorScheme.primary;
    return _Tile(
      onTap: widget.onOpen,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: FutureBuilder<String>(
        future: f,
        builder: (context, snap) {
          final done = snap.connectionState == ConnectionState.done;
          final text = snap.hasError ? tr('هذا التفسير يحتاج إلى الإنترنت.') : (snap.data ?? '');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.t.title, style: const TextStyle(color: kGoldDeep, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (!done)
              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator())
            else ...[
              Text(text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: widget.t.rtl ? TextDirection.rtl : TextDirection.ltr,
                  style: const TextStyle(fontSize: 15.5, height: 1.8)),
              const SizedBox(height: 6),
              Text(tr('عرض المزيد'), style: TextStyle(color: tone, fontWeight: FontWeight.w700, fontSize: 14.5)),
            ],
          ]);
        },
      ),
    );
  }
}
