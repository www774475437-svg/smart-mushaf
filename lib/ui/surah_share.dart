import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import '../services/stage_export.dart';
import '../services/surah_out.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'listen.dart' show ReciterMark;
import 'mushaf_ayah.dart';
import 'mushaf_lines.dart' show SurahFrame;
import 'player.dart' show showWatchSetup;
import 'reciters_screen.dart' show recitersFound, reciterKind;
import 'share_image.dart';
import 'watch_kit.dart';

/// Shares or copies the words of a surah: with the marks of the mushaf or without them, as he chooses in a small
/// menu at the very place he pressed.
Future<void> surahWords(BuildContext context, Offset at, int s, {required bool copy}) async {
  final marks = await showGlassMenu<bool>(context, at, [
    (true, tr('بالتشكيل'), Sf.menu_book_rounded),
    (false, tr('بلا تشكيل'), Sf.text_fields_rounded),
  ]);
  if (marks == null) return;
  final t = SurahOut.text(s, marks: marks);
  if (copy) {
    await Clipboard.setData(ClipboardData(text: t));
    if (context.mounted) toast(context, tr(marks ? 'نُسخت السورة بالتشكيل' : 'نُسخت السورة بلا تشكيل'));
  } else {
    await Share.share(t);
  }
}

/// A reciter chosen for one thing only (a surah's sound or video to be shared): the reciter he listens to stays as
/// he is. [timed]: only those whose ayahs are known in their sound, for the video.
Future<Reciter?> pickReciterFor(BuildContext context, {required int surah, required Reciter now, bool timed = false}) {
  Reciters.I.loadTimed();
  if (!timed) Reciters.I.loadAll();
  return showModalBottomSheet<Reciter>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PickReciter(surah: surah, now: now, timed: timed),
  );
}

class _PickReciter extends StatefulWidget {
  final int surah;
  final Reciter now;
  final bool timed;
  const _PickReciter({required this.surah, required this.now, required this.timed});
  @override
  State<_PickReciter> createState() => _PickReciterState();
}

class _PickReciterState extends State<_PickReciter> {
  String q = '';
  @override
  Widget build(BuildContext context) => OneSheet(
        initial: 0.8,
        builder: (_, ctl) => ListenableBuilder(
          listenable: Reciters.I,
          builder: (context, _) {
            final l = [
              for (final r in recitersFound(q))
                if (r.hasSurah(widget.surah) && (!widget.timed || r.timed || r.perAyah || Reciters.I.timedFor(r) != null) && (q.isEmpty || normalizeAr(r.name).contains(normalizeAr(q)))) r
            ];
            return ListView.builder(
              controller: ctl,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
              itemCount: l.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(tr('اختر القارئ'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    GlassSearch(hint: 'ابحث عن قارئ', padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), onChanged: (v) => setState(() => q = v.trim())),
                  ]);
                }
                final r = l[i - 1];
                final on = r.id == widget.now.id;
                return ListTile(
                  leading: ReciterMark(r.name, on: on),
                  title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: on ? FontWeight.w800 : FontWeight.w600)),
                  subtitle: Text(tr(reciterKind(r)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context))),
                  trailing: on ? Icon(Sf.check_circle_rounded, color: brownOf(context)) : null,
                  onTap: () => Navigator.of(context).pop(r),
                );
              },
            );
          },
        ),
      );
}

/// «مشاركة السورة»: the whole surah as pictures, as a video or as a reciter's voice; each is kept on the phone or
/// shared, and its look is his to change.
class ShareSurahScreen extends StatefulWidget {
  final int s;

  /// 0 picture, 1 video, 2 sound.
  final int tab;
  const ShareSurahScreen({super.key, required this.s, this.tab = 0});
  @override
  State<ShareSurahScreen> createState() => _ShareSurahScreenState();
}

class _ShareSurahScreenState extends State<ShareSurahScreen> {
  late int tab = widget.tab;
  late Reciter who = Reciters.I.current;

  // ---- the pictures
  final _card = GlobalKey();
  late final List<(int, int)> parts = _cut(widget.s);
  int at = 0;
  int ground = 0, shape = 0;
  bool coloured = true;
  bool _fonts = false;

  // ---- what is being made now
  double? going;
  String word = '';
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    if (!who.hasSurah(widget.s)) who = Reciters.I.maher;
    WatchBgs.I.load();
    _ready(0);
  }

  /// The surah in parts, each as much as one picture holds, cut only between ayahs.
  static List<(int, int)> _cut(int s) {
    final q = QuranData.I;
    const most = 88;
    final out = <(int, int)>[];
    var a = q.surahStart[s], n = 0;
    final end = q.surahEndG(s);
    for (var g = a; g <= end; g++) {
      final w = q.cleanWords(g).length;
      if (n > 0 && n + w > most) {
        out.add((a, g - 1));
        a = g;
        n = 0;
      }
      n += w;
    }
    out.add((a, end));
    return out;
  }

  bool get light => kCardGrounds[ground].first.computeLuminance() > 0.5;
  bool _bas(int i) => i == 0 && widget.s != 1 && widget.s != 9;

  Future<void> _ready(int i) async {
    final (a, b) = parts[i];
    await MushafFlow.ready(a, b, dark: !light, tajweed: coloured, basmala: _bas(i));
    if (mounted) setState(() => _fonts = true);
  }

  void _turn(int d) {
    final n = (at + d).clamp(0, parts.length - 1);
    if (n == at) return;
    HapticFeedback.selectionClick();
    setState(() => at = n);
    _ready(n);
  }

  /// Every part drawn and taken as a picture, one after another in this very page.
  Future<List<File>> _pictures() async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/surah_pics');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final back = at;
    final out = <File>[];
    for (var i = 0; i < parts.length; i++) {
      if (_stopped || !mounted) throw const _Stop();
      await MushafFlow.ready(parts[i].$1, parts[i].$2, dark: !light, tajweed: coloured, basmala: _bas(i));
      if (!mounted) throw const _Stop();
      setState(() {
        at = i;
        going = (i + 0.5) / parts.length;
        word = parts.length > 1 ? '${tr('الصورة')} ${ar(i + 1)} ${tr('من')} ${ar(parts.length)}' : tr('تجهيز الصورة');
      });
      // the page is drawn with this part before it is taken
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await WidgetsBinding.instance.endOfFrame;
      final img = await (_card.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final no = parts.length > 1 ? ' ${ar(i + 1)}' : '';
      final f = File('${dir.path}/سورة ${surahName(widget.s)}$no.png');
      await f.writeAsBytes(d!.buffer.asUint8List(), flush: true);
      out.add(f);
    }
    if (mounted) setState(() => at = back);
    return out;
  }

  Future<void> _do(Future<String?> Function() work) async {
    if (going != null) return;
    _stopped = false;
    setState(() {
      going = 0;
      word = tr('يبدأ');
    });
    String? said;
    try {
      said = await work();
    } on _Stop {
      said = null;
    } on GalException catch (e) {
      said = tr(e.type == GalExceptionType.accessDenied ? 'اسمح للتطبيق بإضافة الصور من إعدادات الهاتف، ثم أعد المحاولة.' : 'تعذّر الحفظ في الهاتف.');
    } catch (_) {
      said = _stopped ? null : tr('تعذّر التجهيز. تأكد من اتصال الشبكة ثم أعد المحاولة.');
    }
    if (!mounted) return;
    setState(() {
      going = null;
      word = '';
    });
    if (said != null) toast(context, said);
  }

  Future<void> _picture({required bool keep}) => _do(() async {
        final l = await _pictures();
        if (keep) {
          for (final f in l) {
            await Gal.putImage(f.path);
          }
          return tr(l.length > 1 ? 'حُفظت الصور في هاتفك' : 'حُفظت الصورة في هاتفك');
        }
        await Share.shareXFiles([for (final f in l) XFile(f.path, mimeType: 'image/png')]);
        return null;
      });

  Future<void> _sound({required bool keep}) => _do(() async {
        final f = await SurahOut.voice(who, widget.s, (p) {
          if (mounted) {
            setState(() {
              going = p;
              word = tr('تجهيز التلاوة');
            });
          }
        });
        if (keep && Platform.isAndroid) {
          // the phone's own folder of downloads; where the phone does not allow it, its sharing window opens instead
          try {
            final d = Directory('/storage/emulated/0/Download');
            final to = File('${d.path}/${f.path.split('/').last}');
            await f.copy(to.path);
            if (await to.length() == await f.length()) return tr('حُفظت التلاوة في مجلد التنزيلات');
          } catch (_) {}
        }
        await Share.shareXFiles([XFile(f.path, mimeType: 'audio/mpeg')]);
        return null;
      });

  Future<void> _video({required bool keep}) async {
    if (!StageExport.supported) {
      // on Android the video is made by «القرآن كروما», from this surah's first ayah to its last
      await openChroma(context, surah: widget.s, ayah: 1, to: QuranData.I.surahCount[widget.s]);
      return;
    }
    final ex = StageExport.I;
    void tell() {
      if (mounted && ex.busy) {
        setState(() {
          going = ex.progress;
          word = tr(ex.what.isEmpty ? 'يبدأ' : ex.what);
        });
      }
    }

    ex.addListener(tell);
    // making a video takes minutes, and its end was told by a word that passed in two seconds and was missed
    // (2026-12-30): it is told in a window that stays until he closes it, kept or not
    String? end;
    var kept = false;
    await _do(() async {
      final err = await ex.run(widget.s, who, keep: keep);
      if (err != null) {
        if (!_stopped) end = tr(err).replaceAll('{n}', '${ex.needMb}');
        return null;
      }
      if (keep) {
        kept = true;
        end = tr('حُفظ الفيديو في تطبيق الصور، وتجده في آخر صورك وفي ألبوم «الفيديوهات».');
        return null;
      }
      final f = ex.made;
      if (f != null) await Share.shareXFiles([XFile(f, mimeType: 'video/mp4')]);
      return null;
    });
    ex.removeListener(tell);
    if (end != null && mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => GlassDialog(
          title: Text(tr(kept ? 'تم حفظ الفيديو' : 'لم يُحفظ الفيديو')),
          content: Text(end!),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('حسنًا')))],
        ),
      );
    }
  }

  void _cancel() {
    _stopped = true;
    SurahOut.cancel();
    if (StageExport.I.busy) StageExport.I.cancel();
  }

  // ---------- the page

  Widget _reciterRow() => GroupCard(children: [
        GroupTile(
          icon: Sf.record_voice_over_rounded,
          color: const Color(0xFF8A5E24),
          title: tr('القارئ'),
          subtitle: who.name,
          onTap: () async {
            final r = await pickReciterFor(context, surah: widget.s, now: who, timed: tab == 1);
            if (r != null && mounted) setState(() => who = r);
          },
        ),
      ]);

  Widget _theCard() {
    final (a, b) = parts[at];
    final fg = light ? const Color(0xFF2A2116) : Colors.white;
    final gold = light ? kGoldDeep : kGold;
    final q = QuranData.I;
    return RepaintBoundary(
      key: _card,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: kCardGrounds[ground]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: CardFrame(
          shape: shape,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IgnorePointer(child: SurahFrame(s: widget.s, col: pageColors(light ? ReadTheme.day : ReadTheme.night), height: 42, forceNight: !light)),
            const SizedBox(height: 12),
            MushafFlow(a, b, size: 21, ink: fg, dark: !light, tajweed: coloured, basmala: _bas(at)),
            const SizedBox(height: 12),
            Text(
                parts.length == 1
                    ? 'سورة ${surahName(widget.s)}'
                    : 'سورة ${surahName(widget.s)} • ${a == b ? 'الآية ${ar(q.ayahs[a].a)}' : 'الآيات ${ar(q.ayahs[a].a)} إلى ${ar(q.ayahs[b].a)}'}',
                style: TextStyle(color: gold, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.asset('assets/images/logo.png', width: 20, height: 20)),
              const SizedBox(width: 6),
              Text(tr('تبيان القرآن'), style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: 12)),
            ]),
          ]),
        ),
      ),
    );
  }

  List<Widget> _picturePane() => [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: AnimatedOpacity(opacity: _fonts ? 1 : 0.2, duration: const Duration(milliseconds: 180), child: _theCard())),
        if (parts.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              GlassCircle(Sf.chevron_left_rounded, size: 42, tip: 'السابقة', onTap: at == 0 ? null : () => _turn(-1)),
              SizedBox(width: 110, child: Text('${ar(at + 1)} ${tr('من')} ${ar(parts.length)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              GlassCircle(Sf.chevron_right_rounded, size: 42, tip: 'التالية', onTap: at == parts.length - 1 ? null : () => _turn(1)),
            ]),
          ),
        const SectionTitle('شكل البطاقة'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (var i = 0; i < kCardShapes.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(end: i == kCardShapes.length - 1 ? 0 : 8),
                  child: ShapeChoice(shape: i, label: tr(kCardShapes[i]), on: i == shape, onTap: () => setState(() => shape = i)),
                ),
              ),
          ]),
        ),
        const SectionTitle('الخلفية'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < kCardGrounds.length; i++)
              GestureDetector(
                onTap: () {
                  setState(() => ground = i);
                  _ready(at);
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: kCardGrounds[i]),
                    shape: BoxShape.circle,
                    border: Border.all(color: i == ground ? brownOf(context) : Colors.black12, width: i == ground ? 3 : 1),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        GroupCard(children: [
          SwitchListTile(
            title: Text(tr('تلوين أحكام التجويد'), style: const TextStyle(fontSize: 16)),
            value: coloured,
            onChanged: (v) {
              setState(() => coloured = v);
              _ready(at);
            },
          ),
        ]),
      ];

  List<Widget> _videoPane() => [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              // the stage as it is now, on this surah's first ayah: what is changed under it is seen in it at once
              child: ListenableBuilder(
                listenable: Listenable.merge([WatchBgs.I, AppSettings.I]),
                builder: (_, __) => WatchStage(
                  key: ValueKey('${AppSettings.I.textOf('wbg')}${AppSettings.I.numOf('wFont')}${AppSettings.I.numOf('wMode')}'),
                  frozenG: QuranData.I.surahStart[widget.s],
                  frozenChunk: 0,
                  saved: true,
                ),
              ),
            ),
          ),
        ),
        SectionTitle('التصميم', trailing: GlassCircle(CupertinoIcons.line_horizontal_3, size: 38, tip: 'كل الخلفيات', onTap: () => showWatchSetup(context, only: 2))),
        ListenableBuilder(
          listenable: Listenable.merge([WatchBgs.I, AppSettings.I]),
          builder: (context, _) => SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: WatchBgs.I.all.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final b = WatchBgs.I.all[i];
                final on = b.id == WatchBgs.I.current.id;
                return Pulse(
                  low: 0.95,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      WatchBgs.I.choose(b);
                    },
                    child: Column(children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: on ? brownOf(context) : Colors.transparent, width: 2.5)),
                        child: ClipRRect(borderRadius: BorderRadius.circular(11), child: SizedBox(width: 112, height: 63, child: BgView(b, still: true))),
                      ),
                      Text(tr(b.name), maxLines: 1, style: TextStyle(fontSize: 11.5, height: 1.6, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? brownOf(context) : softInk(context))),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        _reciterRow(),
        if (StageExport.supported)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Seg<int>(
              values: const [1080, 720, 480],
              selected: StageExport.quality,
              label: (v) => v == 1080 ? 'عالية' : (v == 720 ? 'متوسطة' : 'أصغر حجمًا'),
              onChanged: (v) => setState(() => StageExport.quality = v),
            ),
          ),
        if (StageExport.supported)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
            child: Text(tr('السورة الطويلة يطول صنع مقطعها. ابقَ في التطبيق حتى يكتمل.'),
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
          ),
      ];

  List<Widget> _soundPane() => [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SoftCard(
            radius: 26,
            tint: brownOf(context),
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            child: Column(children: [
              IgnorePointer(child: SurahFrame(s: widget.s, col: pageColors(isDark(context) ? ReadTheme.night : ReadTheme.day), height: 46, forceNight: isDark(context) ? true : null)),
              const SizedBox(height: 14),
              Text(who.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
              Text(tr('السورة كاملة في ملف صوتي واحد'), style: TextStyle(fontSize: 13, color: softInk(context), height: 1.7)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        _reciterRow(),
      ];

  @override
  Widget build(BuildContext context) {
    final busy = going != null;
    final onChroma = tab == 1 && !StageExport.supported;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مشاركة السورة'))),
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 110),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: AbsorbPointer(
                absorbing: busy,
                child: LensTabs(
                  items: [(Sf.image_outlined, tr('صورة')), (Sf.movie_creation_rounded, tr('فيديو')), (Sf.graphic_eq_rounded, tr('صوت'))],
                  selected: tab,
                  onChanged: (i) => setState(() => tab = i),
                ),
              ),
            ),
            AbsorbPointer(
              absorbing: busy,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: tab == 0 ? _picturePane() : (tab == 1 ? _videoPane() : _soundPane())),
            ),
          ],
        ),
        // the two answers stand over the page, within reach whatever its length
        Positioned(
          left: 16,
          right: 16,
          bottom: MediaQuery.paddingOf(context).bottom + 12,
          child: busy
              ? Glass(
                  radius: 28,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('$word  ${ar(((going ?? 0) * 100).round().clamp(0, 100))}%', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 7),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(value: (going ?? 0) == 0 ? null : going, minHeight: 6, color: brownOf(context), backgroundColor: brownOf(context).withValues(alpha: 0.15)),
                          ),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      GlassCircle(Sf.close_rounded, size: 42, tip: 'إيقاف', onTap: _cancel),
                    ]),
                  ),
                )
              : onChroma
                  ? SoftButton(label: tr('اصنع الفيديو'), icon: Sf.movie_creation_rounded, onTap: () => _video(keep: false))
                  : Row(children: [
                      Expanded(
                        child: SoftButton(
                          label: tr('مشاركة'),
                          icon: Sf.ios_share_rounded,
                          onTap: () => tab == 0 ? _picture(keep: false) : (tab == 1 ? _video(keep: false) : _sound(keep: false)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SoftButton(
                          label: tr('حفظ في الهاتف'),
                          icon: Sf.download_rounded,
                          soft: true,
                          onTap: () => tab == 0 ? _picture(keep: true) : (tab == 1 ? _video(keep: true) : _sound(keep: true)),
                        ),
                      ),
                    ]),
        ),
      ]),
    );
  }
}

class _Stop implements Exception {
  const _Stop();
}
