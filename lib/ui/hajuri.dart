import 'dart:convert';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../services/settings.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/surah_names.dart';
import '../services/audio.dart';
import '../data/quran.dart' show normalizeAr;
import 'common.dart';
import 'listen_kit.dart';

const String kStore = 'https://github.com/www774475437-svg/smart-mushaf-store/releases/download';
const String _indexUrl = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf-store/main/hajuri/tafsir.json';

/// The recorded lessons of تفسير ابن كثير by الشيخ يحيى الحجوري, series by series.
class HajuriTafsir {
  static List<dynamic>? _data;

  static Future<List<dynamic>> load() async {
    if (_data != null) return _data!;
    final p = await SharedPreferences.getInstance();
    try {
      final r = await http.get(Uri.parse(_indexUrl)).timeout(const Duration(seconds: 40));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        _data = jsonDecode(body) as List;
        try {
          await p.setString('hajuriTafsir', body);
        } catch (_) {}
        return _data!;
      }
    } catch (_) {}
    final saved = p.getString('hajuriTafsir');
    if (saved != null) return _data = jsonDecode(saved) as List;
    throw Exception('offline');
  }
}

/// The name every lesson of this series carries in the player.
const String kHajuriSeries = 'تفسير ابن كثير — الحجوري';

String _seriesName(Map e) {
  final s = e['surah'] as int;
  return s == 0 ? e['title'] as String : 'سورة ${surahName(s)}';
}

String _lessonName(String name, int i) => '$name • الدرس ${ar(i + 1)}';

/// Plays lesson [i] of a series: the sheikh's site first; if it does not answer, the copy kept in the
/// app's store. Where he is, is kept for «تابع».
void _playLesson(Map e, int i) {
  final l = ((e['lessons'] as List)[i] as Map);
  final name = _seriesName(e);
  HeardStore.I.played(kHajuriSeries, _lessonName(name, i));
  AudioCtl.I.playUrl(l['u'] as String, kHajuriSeries, _lessonName(name, i), backup: '$kStore/hajuri-tafsir-${(e['surah'] as int).toString().padLeft(3, '0')}/${l['id']}.mp3');
}

int _heardIn(Map e) {
  final name = _seriesName(e);
  var n = 0;
  for (var i = 0; i < (e['lessons'] as List).length; i++) {
    if (HeardStore.I.heard(kHajuriSeries, _lessonName(name, i))) n++;
  }
  return n;
}

class HajuriTafsirScreen extends StatefulWidget {
  /// Opens straight on the lessons of this surah when it has some.
  final int? surah;
  const HajuriTafsirScreen({super.key, this.surah});
  @override
  State<HajuriTafsirScreen> createState() => _HajuriTafsirScreenState();
}

class _HajuriTafsirScreenState extends State<HajuriTafsirScreen> {
  late Future<List<dynamic>> f;
  bool _jumped = false;
  String _q = '';

  @override
  void initState() {
    super.initState();
    f = HajuriTafsir.load();
    HeardStore.I.load();
  }

  void _open(Map e) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _LessonsScreen(e: e, name: _seriesName(e))));

  /// The lesson he stopped at, if it is still in the list: its series and its place in it.
  (Map<String, dynamic>, int)? _lastOf(List<Map<String, dynamic>> all) {
    final last = HeardStore.I.last(kHajuriSeries);
    if (last == null) return null;
    for (final e in all) {
      final name = _seriesName(e);
      if (!last.startsWith('$name • ')) continue;
      for (var i = 0; i < (e['lessons'] as List).length; i++) {
        if (_lessonName(name, i) == last) return (e, i);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(),
      body: FutureBuilder<List<dynamic>>(
        future: f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr('تعذّر تحميل قائمة الدروس، تأكد من الإنترنت.'), textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
                  const SizedBox(height: 14),
                  SizedBox(width: 200, child: SoftButton(height: 48, soft: true, icon: Sf.replay_rounded, label: tr('أعد المحاولة'), onTap: () => setState(() {
                          f = HajuriTafsir.load();
                        }))),
                ]),
              ),
            );
          }
          final all = snap.data!.cast<Map<String, dynamic>>();
          if (!_jumped && widget.surah != null) {
            _jumped = true;
            final m = all.where((e) => e['surah'] == widget.surah).toList();
            if (m.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _open(m.first));
          }
          return ListenableBuilder(
            listenable: Listenable.merge([HeardStore.I, AudioCtl.I]),
            builder: (context, _) {
              final n = normalizeAr(_q.trim());
              final list = n.isEmpty ? all : [for (final e in all) if (normalizeAr(_seriesName(e)).contains(n)) e];
              var total = 0, heard = 0;
              for (final e in all) {
                total += (e['lessons'] as List).length;
                heard += _heardIn(e);
              }
              final at = _lastOf(all);
              return ListView.builder(
                padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 30),
                itemCount: list.length + 2,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return ListenHead(
                      title: tr('تفسير ابن كثير'),
                      icon: Sf.school_rounded,
                      sub: '${tr('شرح الشيخ يحيى بن علي الحجوري، من موقع الشيخ')}\n${countAr(total, 'درس', 'درسان', 'دروس', 'درسًا')}${heard > 0 ? ' • ${tr('سمعتَ')} ${ar(heard)}' : ''}',
                      go: at == null ? tr('ابدأ من أول درس') : '${tr('تابع')}: ${_lessonName(_seriesName(at.$1), at.$2)}',
                      onGo: all.isEmpty
                          ? null
                          : () {
                              final to = at ?? (all.first, 0);
                              _playLesson(to.$1, to.$2);
                            },
                    );
                  }
                  if (i == 1) return ListenSearch(hint: tr('ابحث عن سورة'), onChanged: (v) => setState(() => _q = v));
                  final e = list[i - 2];
                  final s = e['surah'] as int;
                  final name = _seriesName(e);
                  final count = (e['lessons'] as List).length;
                  final done = _heardIn(e);
                  final last = HeardStore.I.last(kHajuriSeries) ?? '';
                  return ListenRow(
                    first: i == 2,
                    last: i == list.length + 1,
                    lead: s == 0 ? const SizedBox(width: 40, height: 40, child: Icon(Sf.menu_book_rounded, color: kGoldDeep)) : SurahNumberBadge(s),
                    title: name,
                    sub: '${countAr(count, 'درس', 'درسان', 'دروس', 'درسًا')}${done > 0 && done < count ? ' • ${tr('سمعتَ')} ${ar(done)}' : ''}',
                    now: AudioCtl.I.active && AudioCtl.I.surahPlaying == null && AudioCtl.I.customTitle == kHajuriSeries && last.startsWith('$name • '),
                    heard: done == count && count > 0,
                    trailing: const Padding(padding: EdgeInsetsDirectional.only(end: 8), child: SizedBox(height: 44, child: FwdIcon())),
                    onTap: () => _open(e),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _LessonsScreen extends StatelessWidget {
  final Map e;
  final String name;
  const _LessonsScreen({required this.e, required this.name});

  @override
  Widget build(BuildContext context) {
    final ls = (e['lessons'] as List).cast<Map<String, dynamic>>();
    return Scaffold(
      appBar: GlassAppBar(),
      body: ListenableBuilder(
        listenable: Listenable.merge([HeardStore.I, AudioCtl.I]),
        builder: (context, _) {
          final h = HeardStore.I;
          final done = _heardIn(e);
          // where he stopped in this series, or its first lesson not heard yet
          var at = 0;
          final last = h.last(kHajuriSeries);
          var found = false;
          for (var i = 0; i < ls.length; i++) {
            if (_lessonName(name, i) == last) {
              at = i;
              found = true;
            }
          }
          if (!found) {
            for (var i = 0; i < ls.length; i++) {
              if (!h.heard(kHajuriSeries, _lessonName(name, i))) {
                at = i;
                break;
              }
            }
          }
          return ListView.builder(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 30),
            itemCount: ls.length + 1,
            itemBuilder: (context, k) {
              if (k == 0) {
                return ListenHead(
                  title: name,
                  icon: Sf.school_rounded,
                  sub: '${tr(kHajuriSeries)}\n${countAr(ls.length, 'درس', 'درسان', 'دروس', 'درسًا')}${done > 0 ? ' • ${tr('سمعتَ')} ${ar(done)}' : ''}',
                  go: found || done > 0 ? '${tr('تابع')}: ${tr('الدرس')} ${ar(at + 1)}' : tr('تشغيل'),
                  onGo: ls.isEmpty ? null : () => _playLesson(e, at),
                );
              }
              final i = k - 1;
              final l = ls[i];
              final mb = ((l['z'] as num? ?? 0) / 1048576).round();
              final lesson = _lessonName(name, i);
              final now = lessonNow(kHajuriSeries, lesson);
              final heard = h.heard(kHajuriSeries, lesson);
              return ListenRow(
                first: i == 0,
                last: i == ls.length - 1,
                lead: SurahNumberBadge(i + 1),
                title: l['t'] as String,
                sub: mb > 0 ? '${ar(mb)} ${tr('ميجابايت')}' : null,
                now: now,
                heard: heard,
                trailing: LessonPlay(now: now, onPlay: () => _playLesson(e, i)),
                onTap: () => now ? AudioCtl.I.toggle() : _playLesson(e, i),
                onLongPress: () {
                  h.mark(kHajuriSeries, lesson, !heard);
                  toast(context, tr(heard ? 'أُزيلت علامة السماع' : 'عُلّم مسموعًا'));
                },
              );
            },
          );
        },
      ),
    );
  }
}
