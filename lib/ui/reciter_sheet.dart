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

  /// «المزيد» of the tafsirs and of the other languages, opened by his press: closed, the recitations
  /// stand near the top of the sheet.
  bool _moreTafsir = false, _moreLangs = false;

  /// Which of the three places of the reciters is open; it opens where the one he hears now stands.
  int _tab = 0;

  /// The line that opens what is folded under it, and folds it again.
  Widget _moreRow(bool open, String sub, VoidCallback onTap) {
    final soft = softInk(context);
    return ListTile(
      leading: _mark(false, Sf.more_horiz_rounded),
      title: Text(tr(open ? 'أقل' : 'المزيد'), style: const TextStyle(fontSize: 16.5)),
      subtitle: open || sub.isEmpty ? null : Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13)),
      trailing: AnimatedRotation(turns: open ? 0.5 : 0, duration: const Duration(milliseconds: 180), child: Icon(Sf.expand_more_rounded, color: soft)),
      onTap: onTap,
    );
  }
  late Future<List<AudioTafsir>> tafasir;

  @override
  void initState() {
    super.initState();
    tafasir = AudioTafsirService.list();
    _moreLangs = Reciters.I.spoken.skip(1).any((x) => x.id == Reciters.I.currentId);
    if (!Reciters.isHafs(Reciters.I.current) && !Reciters.I.currentId.startsWith('tr:')) _tab = 2;
    Reciters.I.loadTimed();
    WidgetsBinding.instance.addPostFrameCallback((_) => Reciters.I.loadAll());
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
            Material(
              color: _card(ctx),
              borderRadius: BorderRadius.circular(22),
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
    return Material(
      color: _card(context),
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }

  Widget _reciter(Reciter r, {bool strong = false, int? kbps}) {
    void pick() {
      if (strong) Reciters.I.setStrong(r.id, true);
      Reciters.I.select(r.id);
      Navigator.pop(context);
    }

    // the same row as on the page «القرّاء»: the mark of downloading, and beside it the reciter's own page
    if (r.id != kMukhtasarId) {
      return ReciterRow(
          r: r,
          strong: strong,
          kbps: kbps,
          onTap: pick,
          onDownload: () => reciterWays(context, r, onNet: () {
                AudioCtl.I.wayAsked(r);
                pick();
              }));
    }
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
              text: ' (${reciterStyle(r)})',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: (sel ? green : soft)),
            ),
        ]),
        style: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, fontSize: 16.5, color: sel ? green : null),
      ),
      subtitle: r.id == kMukhtasarId
          ? Text('${r.sub} • تُتلى الآية ثم يُقرأ تفسيرها', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13))
          : Text(tr(reciterKind(r)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13)),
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
    return OneSheet(
      initial: 1.0,
      builder: (ctx, sc) => Material(
        type: MaterialType.transparency,
        child: ListenableBuilder(
          listenable: Listenable.merge([Reciters.I, AppSettings.I]),
          builder: (context, _) {
            final rs = Reciters.I;
            // the one list of reciters, shared with the page «القرّاء»
            final shown = recitersFound(q);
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
                // the three places of the reciters, here at the top: nothing waits behind a button at the end of the list
                if (q.isEmpty) ...[
                  const SizedBox(height: 10),
                  LensTabs(items: [for (final t in kReciterTabs) (null, tr(t))], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
                ],
                if (q.isEmpty && _tab == 0) ...[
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
                      // the recorded tafsirs beyond the first two wait under «المزيد»
                      if (_moreTafsir)
                        for (final t in snap.data ?? const <AudioTafsir>[])
                          ListTile(
                            leading: _mark(false, Sf.headphones_rounded),
                            title: Text(t.name, style: const TextStyle(fontSize: 16.5)),
                            subtitle: Text(tr('تفسير مسجَّل بالصوت'), style: TextStyle(color: soft, fontSize: 13)),
                            trailing: FwdIcon(color: soft),
                            onTap: () => _openTafsir(t),
                          ),
                      if ((snap.data ?? const <AudioTafsir>[]).isNotEmpty)
                        _moreRow(_moreTafsir, [for (final t in snap.data!) t.name].join('، '), () => setState(() => _moreTafsir = !_moreTafsir)),
                    ]),
                  ),
                ],
                if (q.isEmpty && _tab == 0) ...[
                  _section('التفسير بلغات أخرى'),
                  _group([
                    // English stands alone; the other languages and the written tafsirs wait under «المزيد»,
                    // which stands open from the start when the one he listens to is among them
                    for (final (i, r) in rs.spoken.indexed)
                      if (i == 0 || _moreLangs)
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
                    if (_moreLangs)
                      ListTile(
                        leading: _mark(false, Sf.menu_book_rounded),
                        title: Text(tr('تفاسير مكتوبة بثلاثين لغة'), style: TextStyle(color: green, fontWeight: FontWeight.w700)),
                        trailing: FwdIcon(color: soft),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TafsirsScreen())),
                      ),
                    _moreRow(_moreLangs, '${[for (final r in rs.spoken.skip(1)) r.name.replaceFirst('معاني القرآن ب', '')].join('، ')}، ${tr('وتفاسير مكتوبة بثلاثين لغة')}',
                        () => setState(() => _moreLangs = !_moreLangs)),
                  ]),
                ],
                if (q.isEmpty) ...[
                  if (_tab == 0) _section('التلاوات'),
                  ...reciterTabRows(context, _tab, (r, strong) => _reciter(r, strong: strong, kbps: _tab == 1 ? (strong ? r.strongCopy!.$2 : r.kbps) : null)),
                ] else ...[
                  _section('التلاوات'),
                  const ReciterDotsKey(),
                  if (rs.loadingAll) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
                  // each row stands by itself in the list: only what is seen is built (two hundred rows built at once
                  // made the sheet come late and stop on its way out)
                  for (final (i, r) in favFirst(shown).indexed) ReciterCardRow(first: i == 0, last: i == shown.length - 1, child: _reciter(r)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
