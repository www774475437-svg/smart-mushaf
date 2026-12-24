import 'package:flutter/material.dart' hide Icon;
import '../services/tr.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import 'common.dart';
import 'listen_kit.dart';

const String kMukhtasarAudioName = 'المختصر الصوتي';
const String kMukhtasarAudioBy = 'عبدالله الأسمري وصابر عبدالحكم';

/// The recorded «المختصر في تفسير القرآن الكريم» (مركز تفسير): the ayahs are recited
/// by صابر عبدالحكم and their tafsir is read by عبدالله الأسمري. One recording per surah.
String mukhtasarAudioUrl(int s) =>
    'https://d1.islamhouse.com/data/ar/ih_sounds/chain_01/mokhtasar-fe-tafceer/ar-${s.toString().padLeft(3, '0')}-mokhtasar-fe-tafceer.mp3';

void playMukhtasarAudio(int s) {
  HeardStore.I.played(kMukhtasarAudioName, 'سورة ${surahName(s)}');
  AudioCtl.I.playUrl(mukhtasarAudioUrl(s), kMukhtasarAudioName, 'سورة ${surahName(s)}');
}

class MukhtasarAudioScreen extends StatefulWidget {
  const MukhtasarAudioScreen({super.key});
  @override
  State<MukhtasarAudioScreen> createState() => _MukhtasarAudioScreenState();
}

class _MukhtasarAudioScreenState extends State<MukhtasarAudioScreen> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    HeardStore.I.load();
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Scaffold(
      appBar: GlassAppBar(),
      body: ListenableBuilder(
        listenable: Listenable.merge([HeardStore.I, AudioCtl.I]),
        builder: (context, _) {
          final h = HeardStore.I;
          final n = normalizeAr(_q.trim());
          final list = [for (var s = 1; s <= 114; s++) if (n.isEmpty || normalizeAr(surahName(s)).contains(n)) s];
          var heard = 0, at = 0;
          final last = h.last(kMukhtasarAudioName);
          for (var s = 1; s <= 114; s++) {
            if (h.heard(kMukhtasarAudioName, 'سورة ${surahName(s)}')) heard++;
            if ('سورة ${surahName(s)}' == last) at = s;
          }
          return ListView.builder(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 30),
            itemCount: list.length + 2,
            itemBuilder: (context, i) {
              if (i == 0) {
                return ListenHead(
                  title: tr(kMukhtasarAudioName),
                  icon: Sf.record_voice_over_rounded,
                  sub: '${tr('المختصر في تفسير القرآن الكريم مسموعًا: تُتلى الآية ثم يُقرأ تفسيرها')}\n${tr('إصدار مركز تفسير • بصوت عبدالله الأسمري • تلاوة صابر عبدالحكم')}${heard > 0 ? '\n${tr('سمعتَ')} ${ar(heard)} ${tr('من')} ${ar(114)}' : ''}',
                  go: at == 0 ? tr('ابدأ من الفاتحة') : '${tr('تابع')}: ${tr('سورة')} ${surahName(at)}',
                  onGo: () => playMukhtasarAudio(at == 0 ? 1 : at),
                );
              }
              if (i == 1) return ListenSearch(hint: tr('ابحث عن سورة'), onChanged: (v) => setState(() => _q = v));
              final s = list[i - 2];
              final lesson = 'سورة ${surahName(s)}';
              final now = lessonNow(kMukhtasarAudioName, lesson);
              final was = h.heard(kMukhtasarAudioName, lesson);
              return ListenRow(
                first: i == 2,
                last: i == list.length + 1,
                lead: SurahNumberBadge(s),
                title: surahName(s),
                sub: '${tr('الجزء')} ${ar(q.ayahs[q.surahStart[s]].juz)}',
                now: now,
                heard: was,
                trailing: LessonPlay(now: now, onPlay: () => playMukhtasarAudio(s)),
                onTap: () => now ? AudioCtl.I.toggle() : playMukhtasarAudio(s),
                onLongPress: () {
                  h.mark(kMukhtasarAudioName, lesson, !was);
                  toast(context, tr(was ? 'أُزيلت علامة السماع' : 'عُلّم مسموعًا'));
                },
              );
            },
          );
        },
      ),
    );
  }
}
