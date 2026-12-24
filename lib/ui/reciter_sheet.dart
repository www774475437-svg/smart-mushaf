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
import 'browse_kit.dart';
import 'common.dart';
import 'listen.dart' show ReciterMark;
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

/// The face of a group of rows on the sheet's glass: the page's own white, a little see-through.
Color _card(BuildContext c) => Theme.of(c).colorScheme.surface.withValues(alpha: isDark(c) ? 0.55 : 0.86);

/// «اختيار التلاوة»: one tidy list to pick the reciter, plus audio tafsir.
Future<void> showReciterSheet(BuildContext context, {int? page}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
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
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Center(child: Text('${t.name} • سورة ${surahName(s)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.6))),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(color: _card(ctx), borderRadius: BorderRadius.circular(22)),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final l in ls)
                    ListTile(
                      leading: _mark(false, Sf.play_arrow_rounded),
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

  /// The round mark before a row that is not a reciter (a recorded tafsir, a lesson), the same size
  /// and colour as a reciter's own mark: full when it is the one in use.
  Widget _mark(bool on, IconData icon) {
    final tone = brownOf(context);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? tone : tone.withValues(alpha: 0.13)),
      child: Icon(icon, size: 22, color: on ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : tone),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
        child: Text(tr(t), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: softInk(context))),
      );

  Widget _group(List<Widget> rows) {
    final items = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) items.add(Divider(height: 1, indent: 74, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4)));
      items.add(rows[i]);
    }
    return Container(
      decoration: BoxDecoration(color: _card(context), borderRadius: BorderRadius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }

  /// What sets this recitation apart from his others: its style or riwaya, or how it plays.
  /// The kind in brackets after his name: مرتل, مجود, معلم, آية بآية, or his riwaya when not حفص.
  static String _style(Reciter r) {
    if (r.perAyah && !r.id.startsWith('tr:')) return 'آية بآية';
    final st = Reciters.styleOf(r);
    return Reciters.isHafs(r) ? st : '$st، ${Reciters.riwayaOf(r).split(' ').first}';
  }

  static String _kindOf(Reciter r) => r.sub.isNotEmpty ? r.sub : (r.perAyah ? 'آية بآية' : 'سورة كاملة');

  Widget _reciter(Reciter r) {
    final sel = Reciters.I.currentId == r.id;
    final green = brownOf(context);
    final soft = softInk(context);
    return ListTile(
      leading: r.id == kMukhtasarId ? _mark(sel, Sf.record_voice_over_rounded) : ReciterMark(r.name, on: sel),
      // the name, and after it, a little smaller, what kind of recitation it is: (مرتل) (مجود)…
      title: Text.rich(
        TextSpan(children: [
          TextSpan(text: r.name.split('(').first.trim()),
          if (r.id != kMukhtasarId)
            TextSpan(
              text: ' (${_style(r)})',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: (sel ? green : soft)),
            ),
        ]),
        style: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, fontSize: 16.5, color: sel ? green : null),
      ),
      subtitle: r.id == kMukhtasarId
          ? Text('${r.sub} • تُتلى الآية ثم يُقرأ تفسيرها', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13))
          : Text(tr(_kindOf(r)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        ReciterDots(r),
        IconButton(
          tooltip: tr('السور والتحميل'),
          icon: Icon(Sf.info_outline_rounded, color: sel ? green : soft),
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
    final green = brownOf(context);
    final soft = softInk(context);
    return DraggableScrollableSheet(
      controller: SheetGrip.of(context),
      initialChildSize: 1.0,
      maxChildSize: 1.0,
      expand: false,
      minChildSize: 0.2,
      snap: true,
      snapSizes: const [0.5],
      snapAnimationDuration: const Duration(milliseconds: 260),
      builder: (ctx, sc) => Material(
        type: MaterialType.transparency,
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
            // (the rule itself is Reciters.isTwin, shared with the reciters page and the listen page's search)
            bool twin(Reciter r) => rs.isTwin(r);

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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
              children: [
                // the head every sheet of the app has: its title in the middle, the way out in its glass circle
                SheetHeader(title: tr('اختيار التلاوة')),
                const SizedBox(height: 4),
                TextField(
                  onChanged: (v) {
                    setState(() => q = v.trim());
                    if (q.isNotEmpty) Reciters.I.loadAll();
                  },
                  decoration: InputDecoration(
                    hintText: tr('ابحث في جميع القرّاء'),
                    prefixIcon: const Icon(Sf.search_rounded),
                    filled: true,
                    fillColor: _card(context),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                  ),
                ),
                if (q.isEmpty) ...[
                  _section('التفسير'),
                  FutureBuilder<List<AudioTafsir>>(
                    future: tafasir,
                    builder: (context, snap) => _group([
                      _reciter(rs.mukhtasar),
                      ListTile(
                        leading: _mark(false, Sf.school_rounded),
                        title: Text(tr('تفسير ابن كثير — يحيى الحجوري'), style: TextStyle(fontSize: 16.5)),
                        subtitle: Text('دروس مسجَّلة • سورة ${surahName(_surah)}', style: TextStyle(color: soft, fontSize: 13)),
                        trailing: FwdIcon(color: soft),
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => HajuriTafsirScreen(surah: _surah))),
                      ),
                      for (final t in snap.data ?? const <AudioTafsir>[])
                        ListTile(
                          leading: _mark(false, Sf.headphones_rounded),
                          title: Text(t.name, style: const TextStyle(fontSize: 16.5)),
                          subtitle: Text(tr('تفسير مسجَّل بالصوت'), style: TextStyle(color: soft, fontSize: 13)),
                          trailing: FwdIcon(color: soft),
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
                        leading: _mark(rs.currentId == r.id, Sf.translate_rounded),
                        title: Text(r.name,
                            style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: rs.currentId == r.id ? FontWeight.w700 : FontWeight.w500,
                                color: rs.currentId == r.id ? green : null)),
                        subtitle: Text('${r.sub} • يُقرأ معنى كل آية بالصوت', style: TextStyle(color: soft, fontSize: 13)),
                        onTap: () {
                          Reciters.I.select(r.id);
                          Navigator.pop(context);
                        },
                      ),
                    ListTile(
                      leading: _mark(false, Sf.menu_book_rounded),
                      title: Text(tr('تفاسير مكتوبة بثلاثين لغة'), style: TextStyle(color: green, fontWeight: FontWeight.w700)),
                      trailing: FwdIcon(color: soft),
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
                    leading: _mark(false, Sf.record_voice_over_rounded),
                    title: Text(tr('جميع القرّاء (أكثر من مئتي تلاوة)'), style: TextStyle(color: green, fontWeight: FontWeight.w700)),
                    trailing: FwdIcon(color: soft),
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
