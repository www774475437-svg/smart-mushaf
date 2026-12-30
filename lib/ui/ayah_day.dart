import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/browse_data.dart' show hijriOf, hijriMonths;
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'reader.dart';
import 'share_image.dart';

const _greg = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _week = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

/// The ayah of this day: the same for everyone on the same date.
int ayahOfDay() {
  final q = QuranData.I;
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(2024, 1, 1)).inDays;
  var g = (days * 7919 + 13) % 6236;
  var tries = 0;
  while ((q.ayahs[g].text.length > 170 || q.ayahs[g].text.length < 40) && tries < 400) {
    g = (g + 97) % 6236;
    tries++;
  }
  return g;
}

/// «آية اليوم»: the two dates of the day, the ayah in the script of the mushaf, its tafsir under
/// it, and the two things to do with it: share it as a picture, or open it in the mushaf.
class AyahDayScreen extends StatefulWidget {
  const AyahDayScreen({super.key});
  @override
  State<AyahDayScreen> createState() => _AyahDayScreenState();
}

class _AyahDayScreenState extends State<AyahDayScreen> {
  final int g = ayahOfDay();
  late String _id = AppSettings.I.tafsirId;
  late Future<String> _tafsir = _load();

  Future<String> _load() async {
    try {
      return await TafsirService.I.get(_id, g);
    } catch (_) {
      // what is inside the app never fails
      for (final b in TafsirService.I.bundledIds) {
        try {
          final t = await TafsirService.I.get(b, g);
          _id = b;
          return t;
        } catch (_) {}
      }
      rethrow;
    }
  }

  Widget _date(BuildContext context, String top, String big, String under) {
    final brown = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 3))],
        ),
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            color: brown.withValues(alpha: isDark(context) ? 0.22 : 0.13),
            child: Text(top, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: brown)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            child: Column(children: [
              Text(big, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.25)),
              Text(under, style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final ay = q.ayahs[g];
    final soft = softInk(context);
    final brown = brownOf(context);
    final now = DateTime.now();
    final h = hijriOf(now, AppSettings.I.numOf('hijriShift', 0));
    String name() {
      try {
        return TafsirService.I.byId(_id).name;
      } catch (_) {
        return tr('التفسير');
      }
    }

    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('آية اليوم'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
        Text(tr(_week[now.weekday - 1]), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: soft, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(children: [
          _date(context, hijriMonths[(h.$2 - 1).clamp(0, 11)], ar(h.$3), '${ar(h.$1)} هـ'),
          const SizedBox(width: 12),
          _date(context, _greg[now.month - 1], ar(now.day), '${ar(now.year)} م'),
        ]),
        const SizedBox(height: 16),
        SoftCard(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Sf.wb_sunny_outlined, color: kGoldDeep, size: 20),
              const SizedBox(width: 6),
              Text('سورة ${surahName(ay.s)}  •  الآية ${ar(ay.a)}', style: const TextStyle(color: kGoldDeep, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
            const SizedBox(height: 10),
            MushafAyah(ay.g, size: 25, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context)),
            const Divider(height: 26),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(name(), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: brown)),
            ),
            const SizedBox(height: 6),
            FutureBuilder<String>(
              future: _tafsir,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(18), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))));
                }
                if (s.hasError || (s.data ?? '').isEmpty) {
                  return Column(children: [
                    Text(tr('تعذّر إحضار التفسير. تأكد من اتصال الشبكة.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
                    TextButton(onPressed: () => setState(() {
                          _tafsir = _load();
                        }), child: Text(tr('أعد المحاولة'))),
                  ]);
                }
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SelectableText(s.data!, style: const TextStyle(fontSize: 16.5, height: 1.95)),
                );
              },
            ),
          ]),
        ),
        const SizedBox(height: 16),
        FutureBuilder<String>(
          future: _tafsir,
          builder: (context, s) => SoftButton(
            label: tr('مشاركة كصورة'),
            icon: Sf.ios_share_rounded,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => ShareImageScreen(g: g, tafsir: s.hasData ? s.data : null, tafsirName: s.hasData ? name() : null))),
          ),
        ),
        const SizedBox(height: 10),
        SoftButton(label: tr('افتحها في المصحف'), icon: Sf.menu_book_rounded, soft: true, onTap: () => MushafScreen.open(context, ay.page, flashG: g)),
      ]),
    );
  }
}
