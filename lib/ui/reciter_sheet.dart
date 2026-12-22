import 'dart:convert';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../services/settings.dart';
import 'package:http/http.dart' as http;

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/audio.dart';
import '../services/tts.dart';
import 'common.dart';
import 'watch_kit.dart' show ReciterDots, ReciterDotsKey;
import 'hajuri.dart';
import 'mukhtasar_audio.dart';
import 'settings_screen.dart';
import 'reciters_screen.dart';

/// Recorded (audio) tafsir series from MP3Quran.
class AudioTafsir {
  final int id;
  final String name;
  const AudioTafsir(this.id, this.name);
}

class AudioTafsirService {
  static List<AudioTafsir>? _list;
  static final Map<int, List<Map<String, dynamic>>> _files = {};

  static Future<List<AudioTafsir>> list() async {
    if (_list != null) return _list!;
    final out = <AudioTafsir>[];
    try {
      final r = await http
          .get(Uri.parse('https://mp3quran.net/api/v3/tafasir?language=ar'))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        dynamic l = j is Map ? j['tafasir'] : j;
        if (l is Map) l = [l];
        for (final e in (l as List)) {
          final m = e as Map<String, dynamic>;
          final id = (m['id'] as num?)?.toInt();
          final name = (m['name'] as String?)?.trim() ?? '';
          if (id != null && name.isNotEmpty) out.add(AudioTafsir(id, name));
        }
      }
    } catch (_) {}
    if (out.isNotEmpty) _list = out;
    return out;
  }

  /// The audio lessons of one tafsir that belong to a surah.
  static Future<List<Map<String, dynamic>>> lessons(int tafsirId, int surah) async {
    if (!_files.containsKey(tafsirId)) {
      final r = await http
          .get(Uri.parse('https://mp3quran.net/api/v3/tafsir?tafsir=$tafsirId&language=ar'))
          .timeout(const Duration(seconds: 30));
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      dynamic t = j is Map ? (j['tafasir'] ?? j['tafsir'] ?? j) : j;
      dynamic soar = t is Map ? (t['soar'] ?? t['data']) : t;
      final all = <Map<String, dynamic>>[];
      if (soar is Map) {
        for (final v in soar.values) {
          if (v is List) {
            for (final e in v) {
              all.add(Map<String, dynamic>.from(e as Map));
            }
          }
        }
      } else if (soar is List) {
        for (final e in soar) {
          all.add(Map<String, dynamic>.from(e as Map));
        }
      }
      _files[tafsirId] = all;
    }
    return _files[tafsirId]!
        .where((e) => ((e['sura_id'] ?? e['surah_id'] ?? e['sura']) as num?)?.toInt() == surah && e['url'] != null)
        .toList();
  }
}

Color _bg(BuildContext c) => isDark(c) ? const Color(0xFF060608) : const Color(0xFFF2F2F7);
Color _card(BuildContext c) => isDark(c) ? const Color(0xFF111113) : const Color(0xFFFFFFFF);

/// «اختيار التلاوة»: one tidy list to pick the reciter, plus audio tafsir.
Future<void> showReciterSheet(BuildContext context, {int? page}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ReciterSheet(page: page),
  );
}

class _ReciterSheet extends StatefulWidget {
  final int? page;
  const _ReciterSheet({this.page});
  @override
  State<_ReciterSheet> createState() => _ReciterSheetState();
}

class _ReciterSheetState extends State<_ReciterSheet> {
  String q = '';
  late Future<List<AudioTafsir>> tafasir;

  @override
  void initState() {
    super.initState();
    tafasir = AudioTafsirService.list();
    Reciters.I.loadTimed();
  }

  bool _m(String name) => q.isEmpty || normalizeAr(name).contains(normalizeAr(q));

  int get _surah => QuranData.I.surahOfPage(widget.page ?? 1);

  Future<void> _ttsPage() async {
    final qd = QuranData.I;
    final ids = qd.pageAyahs[widget.page ?? 1];
    final parts = <String>[];
    for (final g in ids) {
      try {
        parts.add('الآية ${qd.ayahs[g].a}. ${await TafsirService.I.get('muyassar', g)}');
      } catch (_) {}
    }
    if (parts.isEmpty) return;
    await AudioCtl.I.stop();
    Tts.I.speak(parts.join('\n'), key: 'page:${widget.page}');
    if (mounted) {
      toast(context, tr('قراءة التفسير الميسر لهذه الصفحة'));
      Navigator.pop(context);
    }
  }

  Future<void> _openTafsir(AudioTafsir t) async {
    final s = _surah;
    toast(context, tr('جارٍ التحميل…'));
    List<Map<String, dynamic>> ls = [];
    try {
      ls = await AudioTafsirService.lessons(t.id, s);
    } catch (_) {}
    if (!mounted) return;
    if (ls.isEmpty) {
      toast(context, 'لا توجد تسجيلات لسورة ${surahName(s)} في هذا التفسير');
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: _bg(context),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Center(child: Text('${t.name} • سورة ${surahName(s)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(color: _card(ctx), borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  for (final l in ls)
                    ListTile(
                      leading: _mark(false),
                      title: Text('${l['name'] ?? 'درس'}'),
                      onTap: () {
                        Tts.I.stop();
                        AudioCtl.I.playUrl('${l['url']}', t.name, '${l['name'] ?? surahName(s)}');
                        Navigator.pop(ctx);
                        Navigator.pop(context);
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

  /// The round mark before a row: full when it is the one in use.
  Widget _mark(bool on) {
    final tone = Theme.of(context).colorScheme.primary;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? tone : tone.withValues(alpha: 0.11)),
      child: Icon(Sf.play_arrow_rounded, size: 22, color: on ? Colors.white : tone),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
        child: Text(tr(t), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55))),
      );

  Widget _group(List<Widget> rows) {
    final items = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) items.add(Divider(height: 1, indent: 60, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4)));
      items.add(rows[i]);
    }
    return Container(
      decoration: BoxDecoration(color: _card(context), borderRadius: BorderRadius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }

  /// What sets this recitation apart from his others: its style or riwaya, or how it plays.
  static String _bare(String n) => normalizeAr(n.split('(').first.trim()).replaceAll(' ', '');

  /// The kind in brackets after his name: مرتل, مجود, معلم, آية بآية, or his riwaya when not حفص.
  static String _style(Reciter r) {
    if (r.perAyah && !r.id.startsWith('tr:')) return 'آية بآية';
    final st = Reciters.styleOf(r);
    return Reciters.isHafs(r) ? st : '$st، ${Reciters.riwayaOf(r).split(' ').first}';
  }

  static String _kindOf(Reciter r) => r.sub.isNotEmpty ? r.sub : (r.perAyah ? 'آية بآية' : 'سورة كاملة');

  Widget _reciter(Reciter r) {
    final sel = Reciters.I.currentId == r.id;
    final green = Theme.of(context).colorScheme.primary;
    return ListTile(
      leading: _mark(sel),
      // the name, and after it, a little smaller, what kind of recitation it is: (مرتل) (مجود)…
      title: Text.rich(
        TextSpan(children: [
          TextSpan(text: r.name.split('(').first.trim()),
          if (r.id != kMukhtasarId)
            TextSpan(
              text: ' (${_style(r)})',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: (sel ? green : Theme.of(context).hintColor)),
            ),
        ]),
        style: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, fontSize: 16.5, color: sel ? green : null),
      ),
      subtitle: r.id == kMukhtasarId
          ? Text('${r.sub} • تُتلى الآية ثم يُقرأ تفسيرها', style: const TextStyle(color: kGoldDeep))
          : Text(tr(_kindOf(r)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        ReciterDots(r),
        IconButton(
          tooltip: tr('السور والتحميل'),
          icon: Icon(Sf.info_outline_rounded, color: green),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReciterSurahsScreen(r: r))),
        ),
      ]),
      onTap: () {
        Reciters.I.select(r.id);
        Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final green = Theme.of(context).colorScheme.primary;
    return DraggableScrollableSheet(
      initialChildSize: 1.0,
      maxChildSize: 1.0,
      expand: false,
      minChildSize: 0.2,
      snap: true,
      snapSizes: const [0.5],
      snapAnimationDuration: const Duration(milliseconds: 260),
      builder: (ctx, sc) => Container(
        decoration: BoxDecoration(color: _bg(context), borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
        child: ListenableBuilder(
          listenable: Reciters.I,
          builder: (context, _) {
            final rs = Reciters.I;
            // one row per reciter: the continuous recording when there is one
            final seen = <String>{};
            final list = <Reciter>[];
            // a search looks through every reciter the app knows, each of his recitations on its own row
            // the same voice is listed once: a recitation the app times word by word stands for the same
            // reciter's plain copy of it (the same files on mp3quran), for his ayah-by-ayah copy, and for
            // his teaching mushaf; his other kinds (the mujawwad) keep their rows
            final timedBase = {for (final t in rs.timed) t.base};
            final timedHafs = {for (final t in rs.timed) if (Reciters.isHafs(t)) _bare(t.name)};
            bool twin(Reciter r) {
              if (r.custom || r.timed || r.id == rs.hajuri.id) return false;
              if (timedBase.contains(r.base)) return true;
              final k = _bare(r.name);
              if (!timedHafs.contains(k)) return false;
              if (r.perAyah) return true;
              final st = Reciters.styleOf(r);
              return Reciters.isHafs(r) && (st == 'مرتل' || st == 'معلم');
            }

            for (final r in [rs.hajuri, ...rs.timed, ...rs.perAyah, ...rs.custom, if (q.isNotEmpty) ...rs.all]) {
              if (twin(r)) continue;
              // in a search each of his recitations has its own row, told apart by its kind; the same
              // recitation from two sources shows once
              final key = q.isNotEmpty ? '${normalizeAr(r.name)}|${_kindOf(r)}' : normalizeAr(r.name.split('(').first.trim());
              if (r.custom || seen.add(key)) list.add(r);
            }
            // the recitations timed word by word (the green dot) come first, then the rest, each part by name
            int timedFirst(Reciter r) => ReciterDots.weighed(r) ? 0 : (ReciterDots.timed(r) ? 1 : 2);
            list.sort((a, b) {
              final t = timedFirst(a).compareTo(timedFirst(b));
              return t != 0 ? t : normalizeAr(a.name).compareTo(normalizeAr(b.name));
            });
            final shown = list.where((r) => _m(r.name)).toList();
            return ListView(
              controller: sc,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
              children: [
                Row(
                  children: [
                    const SizedBox(width: 40),
                    Expanded(
                      child: Text(tr('اختيار التلاوة'),
                          textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Glass(
                        radius: 18,
                        child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(Sf.close_rounded, size: 19, color: isDark(context) ? Colors.white : const Color(0xFF1F1B14))),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) {
                    setState(() => q = v.trim());
                    if (q.isNotEmpty) Reciters.I.loadAll();
                  },
                  decoration: InputDecoration(
                    hintText: tr('ابحث في جميع القرّاء'),
                    prefixIcon: const Icon(Sf.search_rounded),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (q.isEmpty) ...[
                  _section('التفسير'),
                  FutureBuilder<List<AudioTafsir>>(
                    future: tafasir,
                    builder: (context, snap) => _group([
                      _reciter(rs.mukhtasar),
                      ListTile(
                        leading: _mark(false),
                        title: Text(tr('تفسير ابن كثير — يحيى الحجوري'), style: TextStyle(fontSize: 16.5)),
                        subtitle: Text('دروس مسجَّلة • سورة ${surahName(_surah)}', style: const TextStyle(color: kGoldDeep)),
                        trailing: const FwdIcon(color: Colors.grey),
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => HajuriTafsirScreen(surah: _surah))),
                      ),
                      for (final t in snap.data ?? const <AudioTafsir>[])
                        ListTile(
                          leading: _mark(false),
                          title: Text(t.name, style: const TextStyle(fontSize: 16.5)),
                          subtitle: Text(tr('تفسير مسجَّل بالصوت'), style: TextStyle(color: kGoldDeep)),
                          trailing: const FwdIcon(color: Colors.grey),
                          onTap: () => _openTafsir(t),
                        ),
                    ]),
                  ),
                ],
                if (q.isEmpty) ...[
                  _section('التفسير بلغات أخرى'),
                  _group([
                    for (final r in rs.spoken)
                      ListTile(
                        leading: _mark(rs.currentId == r.id),
                        title: Text(r.name,
                            style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: rs.currentId == r.id ? FontWeight.w700 : FontWeight.w500,
                                color: rs.currentId == r.id ? green : null)),
                        subtitle: Text('${r.sub} • يُقرأ معنى كل آية بالصوت', style: const TextStyle(color: kGoldDeep)),
                        onTap: () {
                          Reciters.I.select(r.id);
                          Navigator.pop(context);
                        },
                      ),
                    ListTile(
                      leading: Icon(Sf.translate_rounded, color: green),
                      title: Text(tr('تفاسير مكتوبة بثلاثين لغة'), style: TextStyle(color: green, fontWeight: FontWeight.w600)),
                      trailing: const FwdIcon(color: Colors.grey),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TafsirsScreen())),
                    ),
                  ]),
                ],
                _section('التلاوات'),
                const ReciterDotsKey(),
                if (rs.loadingTimed) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
                _group([for (final r in shown) _reciter(r)]),
                const SizedBox(height: 12),
                _group([
                  ListTile(
                    leading: Icon(Sf.record_voice_over_outlined, color: green),
                    title: Text(tr('جميع القرّاء (أكثر من مئتي تلاوة)'), style: TextStyle(color: green, fontWeight: FontWeight.w600)),
                    trailing: const FwdIcon(color: Colors.grey),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecitersScreen(pick: true))),
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}
