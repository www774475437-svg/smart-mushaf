import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'our_apps.dart';
import 'page_route.dart';
import '../services/new_ver.dart';
import '../services/lite.dart';
import '../services/share.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/quran.dart' show normalizeAr;
import '../data/reciters.dart';
import '../data/layout.dart';
import '../data/riwaya.dart';
import '../data/tafsir.dart';
import '../services/lang_pack.dart';
import '../services/readers.dart';
import '../services/settings.dart';
import '../services/shake.dart';
import '../services/support.dart';
import 'support_screen.dart';
import 'about_screen.dart';
import 'features.dart';
import 'help_screen.dart';
import 'account.dart';
import 'browse_kit.dart' show barRoom, softInk;
import 'notifications_screen.dart';
import 'weekly_goals.dart';
import 'storage_screen.dart';
import '../services/storage_map.dart' show kStorageOn;
import 'app_icon.dart';
import 'books.dart';
import 'mushaf_lines.dart' show FaceMini;
import '../services/cloud.dart';
import 'common.dart';
import 'durar.dart' show pickFace;
import 'durar_forum.dart';
import 'hifz_extras.dart';
import 'licenses.dart';
import 'reciters_screen.dart';
import '../services/majlis_store.dart';
import 'topics_screen.dart';
import 'welcome.dart';
import 'hints.dart';

/// What scrolls up under the clock melts into the page there.
class _MeltHead extends StatelessWidget {
  final Widget child;
  const _MeltHead({required this.child});
  @override
  Widget build(BuildContext context) {
    final ground = Theme.of(context).scaffoldBackgroundColor;
    final top = MediaQuery.paddingOf(context).top;
    return Stack(children: [
      child,
      PositionedDirectional(
        start: 0,
        end: 0,
        top: 0,
        height: top + 14,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [ground, ground, ground.withValues(alpha: 0)],
                stops: [0, top / (top + 14) * 0.72, 1],
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const brown = Color(0xFF8A5E24);
    return settingsTheme(
      context,
      Scaffold(
      // the list runs on under the floating bar, as on every main page (its own room at the end
      // clears the bar); it is not cut off above it
      // and at the head it melts under the clock instead of being cut across by a straight line
      body: RowTones(tones: _tones, child: _MeltHead(child: ListenableBuilder(
        listenable: Listenable.merge([AppSettings.I, Reciters.I, _setQ, if (kDurarOn) Cloud.I]),
        builder: (context, _) {
          return ListView(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: barRoom(context) + 20),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GlassCircle(Sf.close_rounded, onTap: () => Navigator.of(context).maybePop()),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(tr('إعدادات'), style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 8),
                  // a word typed here leaves only the settings that carry it
                  TextField(
                    onChanged: (v) => _setQ.value = v.trim(),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: tr('ابحث في الإعدادات، مثل: القارئ'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      isDense: true,
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                ]),
              ),
              if (_setQ.value.isEmpty)
                ..._main(context)
              else
                for (final k in partTitles.keys) _grp(tr(partTitles[k]!), part(context, k)),
            ],
          );
        },
      ))),
    ));
  }

  /// The rows of one part of the settings, by its key; the main page lists the parts, each
  /// opening a page of its own, and the search lays them all out.
  List<Widget> part(BuildContext context, String k) {
    final st = AppSettings.I;
    switch (k) {
      case 'mode':
        return [_modeTabs(st)];
      case 'look':
        return [..._lookColours(context, st), ..._lookFont(context, st), ..._lookShape(context, st)];
      case 'read':
        return [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    children: [
                      const IconSquare(Sf.swipe_rounded, kEmerald),
                      const SizedBox(width: 14),
                      Expanded(child: Text(tr('طريقة القراءة'), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16.5))),
                      Pills<bool>(
                        values: const [false, true],
                        selected: st.scrollMode,
                        label: (v) => v ? 'تمرير عمودي' : 'تقليب',
                        onChanged: (v) => st.scrollMode = v,
                      ),
                    ],
                  ),
                ),
                // «أرقام الآيات»: as the printed mushaf writes them, or 1 2 3 (asked 2027-01-01)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Row(
                    children: [
                      const IconSquare(Sf.tag_rounded, Color(0xFF8A5E24)),
                      const SizedBox(width: 14),
                      Expanded(child: Text(tr('أرقام الآيات'), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16.5))),
                      Pills<bool>(
                        values: const [false, true],
                        selected: st.plainNums,
                        label: (v) => v ? '123' : '١٢٣',
                        onChanged: (v) => st.setNum('ayahNums', v ? 1 : 0),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    children: [
                      const IconSquare(Sf.slow_motion_video_rounded, Color(0xFF1565C0)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text('التمرير التلقائي: ${st.scrollMode ? 'الصفحة في' : 'صفحة كل'} ${ar(st.autoSeconds)} ثانية',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      ),
                    ],
                  ),
                ),
                Slider(
                  min: 10,
                  max: 300,
                  divisions: 29,
                  value: st.autoSeconds.toDouble().clamp(10.0, 300.0),
                  onChanged: (v) => st.autoSeconds = v.round(),
                ),
                SwitchListTile(
                  secondary: const IconSquare(Sf.light_mode_rounded, Color(0xFFF9A825)),
                  title: Text(tr('إبقاء الشاشة مضاءة أثناء القراءة'), style: TextStyle(fontWeight: FontWeight.w600)),
                  value: st.keepAwake,
                  onChanged: (v) => st.keepAwake = v,
                ),
                SwitchListTile(
                  secondary: const IconSquare(Sf.sync_alt_rounded, Color(0xFF6A4C93)),
                  title: Text(tr('تقليب الصفحات مع التلاوة'), style: TextStyle(fontWeight: FontWeight.w600)),
                  value: st.followAudio,
                  onChanged: (v) => st.followAudio = v,
                ),
              
        ];
      case 'riwaya':
        return [
                GroupTile(
                  icon: Sf.auto_stories_rounded,
                  color: const Color(0xFF00838F),
                  title: tr('الرواية المختارة'),
                  subtitle: riwayaById(st.riwaya).name,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RiwayatScreen())),
                ),
              
        ];
      case 'audio':
        return [
                GroupTile(
                  icon: Sf.mic_rounded,
                  color: kEmerald,
                  title: tr('القارئ'),
                  subtitle: Reciters.I.current.name,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecitersScreen())),
                ),
                // Apple's own permission is asked for; it opens by itself once they give it (asked 2026-12-31)
                GroupTile(icon: Sf.directions_car_rounded, color: const Color(0xFF4F5B66), title: tr('شاشة السيارة'), subtitle: tr('ستتوفر قريبًا، إن شاء الله')),
                _stepper(context, Sf.speed_rounded, const Color(0xFF1565C0), 'سرعة التلاوة', '${st.speed}×', () {
                  const s = [1.0, 1.25, 1.5];
                  final i = s.indexOf(st.speed);
                  if (i > 0) st.speed = s[i - 1];
                }, () {
                  const s = [1.0, 1.25, 1.5];
                  final i = s.indexOf(st.speed);
                  if (i < s.length - 1) st.speed = s[i < 0 ? 0 : i + 1];
                }),
                _stepper(context, Sf.repeat_one_rounded, const Color(0xFF2E7D32), 'تكرار كل آية',
                    '${ar(st.repeatAyah)} ${st.repeatAyah == 1 ? 'مرة' : 'مرات'}', () {
                  // one by one up to ten, then in wider steps up to a hundred
                  const big = [10, 15, 20, 30, 40, 50, 70, 100];
                  final v = st.repeatAyah;
                  if (v > 10) {
                    st.repeatAyah = big.lastWhere((x) => x < v, orElse: () => 10);
                  } else if (v > 1) {
                    st.repeatAyah = v - 1;
                  }
                }, () {
                  const big = [15, 20, 30, 40, 50, 70, 100];
                  final v = st.repeatAyah;
                  if (v < 10) {
                    st.repeatAyah = v + 1;
                  } else if (v < 100) {
                    st.repeatAyah = big.firstWhere((x) => x > v, orElse: () => 100);
                  }
                }),
                _stepper(context, Sf.repeat_rounded, const Color(0xFFEF6C00), 'تكرار المقطع',
                    st.repeatRange == 0 ? 'بلا توقف' : '${ar(st.repeatRange)} ${st.repeatRange == 1 ? 'مرة' : 'مرات'}', () {
                  const big = [10, 15, 20, 30, 40, 50, 70, 100];
                  final v = st.repeatRange;
                  if (v == 0) {
                    st.repeatRange = 100;
                  } else if (v > 10) {
                    st.repeatRange = big.lastWhere((x) => x < v, orElse: () => 10);
                  } else if (v > 1) {
                    st.repeatRange = v - 1;
                  }
                }, () {
                  const big = [15, 20, 30, 40, 50, 70, 100];
                  final v = st.repeatRange;
                  if (v == 0) return;
                  if (v < 10) {
                    st.repeatRange = v + 1;
                  } else {
                    st.repeatRange = v >= 100 ? 0 : big.firstWhere((x) => x > v, orElse: () => 100);
                  }
                }),
                SwitchListTile(
                  secondary: const IconSquare(Sf.playlist_play_rounded, Color(0xFF00838F)),
                  title: Text(tr('المتابعة إلى السورة التالية'), style: TextStyle(fontWeight: FontWeight.w600)),
                  value: st.continueNext,
                  onChanged: (v) => st.continueNext = v,
                ),
              
        ];
      case 'tafsir':
        return [
                GroupTile(
                  icon: Sf.lightbulb_rounded,
                  color: kGoldDeep,
                  title: tr('التفسير الافتراضي'),
                  subtitle: TafsirService.I.byId(st.tafsirId).name,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TafsirsScreen())),
                ),
                GroupTile(
                  icon: Sf.download_for_offline_rounded,
                  color: const Color(0xFF37474F),
                  title: tr('تحميل التفاسير بدون إنترنت'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TafsirsScreen())),
                ),
                SwitchListTile(
                  secondary: const IconSquare(Sf.translate_rounded, Color(0xFF1565C0)),
                  title: Text(tr('إظهار الترجمة الإنجليزية'), style: TextStyle(fontWeight: FontWeight.w600)),
                  value: st.showTranslation,
                  onChanged: (v) => st.showTranslation = v,
                ),
                _stepper(context, Sf.record_voice_over_rounded, const Color(0xFF6A4C93), 'سرعة قراءة التفسير',
                    ar((st.ttsRate * 100).round()), () {
                  if (st.ttsRate > 0.25) st.ttsRate = ((st.ttsRate - 0.05) * 100).round() / 100;
                }, () {
                  if (st.ttsRate < 0.8) st.ttsRate = ((st.ttsRate + 0.05) * 100).round() / 100;
                }),
              
        ];
      case 'lang':
        return [
                ListTile(
                  leading: const IconSquare(Sf.language_rounded, kEmerald),
                  title: Text(tr('لغة المعاني والصوت'), style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(kLangNative[st.lang] ?? st.lang),
                  trailing: const FwdIcon(),
                  onTap: () => showLanguagePicker(context),
                ),
                ListTile(
                  leading: const IconSquare(Sf.palette_outlined, kEmerald),
                  title: Text(tr('المصحف الموضوعي'), style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(st.topicColors ? tr('تلوين الآيات بحسب الموضوع: مفعّل') : 'تلوين الآيات بحسب الموضوع'),
                  trailing: const FwdIcon(),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TopicsScreen())),
                ),
              
        ];
      case 'review':
        return notifyRows(context);
      case 'about':
        return [
          GroupTile(
            icon: Sf.star_rounded,
            color: const Color(0xFFE0A400),
            title: tr('قيّم التطبيق'),
            subtitle: tr('رأيك في صفحة التطبيق في المتجر'),
            onTap: () => NewVer.open(rate: true),
          ),
          ..._shareRows(context),
          _hintsRow(context),
          ..._helpRows(context),
        ];
    }
    return const [];
  }

  List<Widget> _shareRows(BuildContext context) => [
        GroupTile(
          icon: Sf.ios_share_rounded,
          color: const Color(0xFF8A5E24),
          title: tr('الأجر بالنشر'),
          subtitle: tr('ادعُ غيرك إلى التطبيق'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShareAppScreen())),
        ),
        if (SupportStore.I.shown)
          GroupTile(
            icon: Sf.card_giftcard_rounded,
            color: const Color(0xFF2F7D5B),
            title: tr('ادعم التطبيق'),
            subtitle: tr('ساهم في انتشاره، والدالُّ على الخير كفاعله'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportScreen())),
          ),
      ];

  /// Every tip of the app shows again, one at a time, where it belongs.
  Widget _hintsRow(BuildContext context) => GroupTile(
        icon: Sf.lightbulb_outline_rounded,
        color: const Color(0xFFE0A400),
        title: tr('أعد التلميحات'),
        subtitle: tr('تظهر لك تلميحات التطبيق من جديد، كل واحدة في مكانها'),
        onTap: () {
          Hints.reset();
          toast(context, tr('ستظهر التلميحات من جديد'));
        },
      );

  List<Widget> _helpRows(BuildContext context) => [
        GroupTile(
          icon: Sf.lightbulb_rounded,
          color: const Color(0xFFE08A2E),
          title: tr('مميزات التطبيق'),
          subtitle: tr('كل ما في التطبيق في صفحة واحدة'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeaturesScreen())),
        ),
        GroupTile(
          icon: Sf.help_outline_rounded,
          color: const Color(0xFF34C759),
          title: tr('المساعدة'),
          subtitle: tr('أسئلة وأجوبة، وتواصل معنا داخل التطبيق'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpScreen())),
        ),
        GroupTile(
          icon: Sf.info_outline_rounded,
          color: const Color(0xFF607D8B),
          title: tr('عن التطبيق'),
          subtitle: tr('المطوّر، والخصوصية والمصادر'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
        ),
      ];

  /// The marks of this page, each its own colour, and none like the one above it.
  static final _tones = <IconData, Color>{
    Sf.cloud_done_rounded: const Color(0xFF007AFF),
    Sf.backup_rounded: const Color(0xFF007AFF),
    Sf.palette_rounded: const Color(0xFFFF9500),
    Sf.menu_book_rounded: const Color(0xFF34C759),
    Sf.headphones_rounded: const Color(0xFFFF2D55),
    Sf.lightbulb_rounded: const Color(0xFF5856D6),
    Sf.notifications_active_rounded: const Color(0xFFFF3B30),
    Sf.event_available_rounded: const Color(0xFF30B0C7),
    Sf.language_rounded: const Color(0xFF007AFF),
    Sf.phone_iphone_rounded: const Color(0xFF8E8E93),
    Sf.speed_rounded: const Color(0xFF34C759),
    Sf.lightbulb_outline_rounded: const Color(0xFFFFB300),
    Sf.help_outline_rounded: const Color(0xFF34C759),
    Sf.info_outline_rounded: const Color(0xFF5856D6),
    Sf.ios_share_rounded: const Color(0xFF32ADE6),
    Sf.card_giftcard_rounded: const Color(0xFFC08A2E),
    Sf.star_rounded: const Color(0xFFFFB300),
    Sf.pie_chart_rounded: const Color(0xFFF09A37),
  };

  static const partTitles = {
    'mode': 'المظهر',
    'look': 'الألوان والخط',
    'read': 'القراءة',
    'riwaya': 'الرواية',
    'audio': 'الصوت والتلاوة',
    'tafsir': 'التفسير والترجمة',
    'lang': 'اللغة والمصحف الموضوعي',
    'review': 'الإشعارات',
    'about': 'عام',
  };


  /// Light, dark, or as the phone is: on the main page of the settings, by itself.
  Widget _modeTabs(AppSettings st) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: LensTabs(
          items: [
            (Sf.brightness_auto_rounded, tr('حسب الجهاز')),
            (Sf.light_mode_rounded, tr('فاتح')),
            (Sf.dark_mode_rounded, tr('ليلي')),
          ],
          selected: st.themeAuto ? 0 : (st.theme == ReadTheme.night ? 2 : 1),
          onChanged: (i) {
            if (i == 0) {
              st.themeAuto = true;
            } else if (i == 1) {
              st.theme = st.themeSaved == ReadTheme.night ? ReadTheme.day : st.themeSaved;
            } else {
              st.theme = ReadTheme.night;
            }
          },
        ),
      );

  List<Widget> _lookColours(BuildContext context, AppSettings st) => [
        Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 14), child: _accents(context, st)),
      ];

  List<Widget> _lookPage(BuildContext context, AppSettings st) => [
        Padding(padding: const EdgeInsets.fromLTRB(14, 16, 14, 14), child: _themeDots(context, st)),
      ];

  List<Widget> _lookFont(BuildContext context, AppSettings st) {
    final dark = isDark(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Row(children: [
          const IconSquare(Sf.format_size_rounded, kGoldDeep),
          const SizedBox(width: 14),
          Expanded(child: Text(tr('حجم خط المصحف'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16.5))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: accentOf(dark).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(ar(st.fontSize.round()), style: TextStyle(fontWeight: FontWeight.w800, color: accentOf(dark))),
          ),
        ]),
      ),
      Row(children: [
        const SizedBox(width: 16),
        Text('ع', style: TextStyle(fontSize: 13, color: softInk(context))),
        Expanded(child: Slider(min: 16, max: 40, divisions: 24, value: st.fontSize, onChanged: (v) => st.fontSize = v)),
        Text('ع', style: TextStyle(fontSize: 22, color: softInk(context))),
        const SizedBox(width: 16),
      ]),
      // the size as it will look, on the page's own colour
      Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: {ReadTheme.day: const Color(0xFFFFFFFF), ReadTheme.paper: const Color(0xFFF6EBD2), ReadTheme.night: const Color(0xFF141414)}[st.theme],
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: dark ? Colors.white12 : const Color(0x14000000)),
        ),
        child: Text('ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: quranFont(), fontSize: st.fontSize, height: 1.9, color: st.theme == ReadTheme.night ? const Color(0xFFEDE6D6) : Colors.black)),
      ),
      // the tafsirs and the translations: their letter and its size, for every place they are read in
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(children: [
          const IconSquare(Sf.menu_book_rounded, kGoldDeep),
          const SizedBox(width: 14),
          Expanded(child: Text(tr('خط التفسير'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16.5))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: accentOf(dark).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(ar(st.bookFont.round()), style: TextStyle(fontWeight: FontWeight.w800, color: accentOf(dark))),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Seg<String>(
          values: [for (final f in kTafsirFonts) f.$1],
          selected: st.tafsirFont,
          label: (f) => kTafsirFonts.firstWhere((e) => e.$1 == f).$2,
          onChanged: (f) => st.tafsirFont = f,
        ),
      ),
      Row(children: [
        const SizedBox(width: 16),
        Text('ع', style: TextStyle(fontSize: 13, color: softInk(context))),
        Expanded(child: Slider(min: 13, max: 30, divisions: 17, value: st.bookFont.clamp(13, 30).toDouble(), onChanged: (v) => st.bookFont = v)),
        Text('ع', style: TextStyle(fontSize: 22, color: softInk(context))),
        const SizedBox(width: 16),
      ]),
      Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: {ReadTheme.day: const Color(0xFFFFFFFF), ReadTheme.paper: const Color(0xFFF6EBD2), ReadTheme.night: const Color(0xFF141414)}[st.theme],
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: dark ? Colors.white12 : const Color(0x14000000)),
        ),
        child: Text('الثناء على الله بصفاته التي كلُّها أوصاف كمال، وبنعمه الظاهرة والباطنة، الدينية والدنيوية.',
            textAlign: TextAlign.start,
            style: TextStyle(
                fontFamily: st.tafsirFont, fontSize: st.bookFont, height: 1.85, color: st.theme == ReadTheme.night ? const Color(0xFFEDE6D6) : Colors.black)),
      ),
    ];
  }

  List<Widget> _lookShape(BuildContext context, AppSettings st) => [
        if (AppIconSwitch.possible)
          GroupTile(
            icon: Sf.apps_rounded,
            color: kGoldDeep,
            title: tr('أيقونة التطبيق'),
            subtitle: tr('اختر شكل أيقونة التطبيق'),
            onTap: () => showAppIconPicker(context),
          ),
        GroupTile(
          icon: Sf.crop_square_rounded,
          color: kGold,
          title: tr('إطار الصفحة'),
          subtitle: tr('حافة أوراق المصحف على طرف الصفحة'),
          trailing: Switch(value: st.showPageFrame, onChanged: (v) => st.showPageFrame = v),
          onTap: () => st.showPageFrame = !st.showPageFrame,
        ),
        GroupTile(
          icon: Sf.menu_book_rounded,
          color: kGold,
          title: tr('فتح المصحف مباشرة'),
          subtitle: tr('عند تشغيل التطبيق، على آخر صفحة قرأتها'),
          trailing: Switch(value: st.openMushaf, onChanged: (v) => st.openMushaf = v),
          onTap: () => st.openMushaf = !st.openMushaf,
        ),
        GroupTile(
          icon: Sf.dashboard_customize_outlined,
          color: kGold,
          title: tr('الشريط السفلي المتحرك'),
          subtitle: tr('ينكمش إلى دائرة عند النزول، ويعود عند الصعود'),
          trailing: Switch(value: st.navShrink, onChanged: (v) => st.navShrink = v),
          onTap: () => st.navShrink = !st.navShrink,
        ),
      ];

  /// «الألوان والخط» in cards of their own: the app's colour, the page's, the mushaf's script, the shape.
  List<Widget> lookCards(BuildContext context) {
    final st = AppSettings.I;
    return [
      GroupCard(title: tr('لون التطبيق'), children: _lookColours(context, st)),
      GroupCard(title: tr('لون الصفحة'), children: _lookPage(context, st)),
      GroupCard(title: tr('خط المصحف'), children: _lookFont(context, st)),
      GroupCard(title: tr('الشكل'), children: _lookShape(context, st)),
    ];
  }

  /// The short list of the main page: every row opens a page of its own.
  List<Widget> _main(BuildContext context) {
    final st = AppSettings.I;
    void open(String title, List<String> keys) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsPartScreen(title: title, keys: keys)));
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return [
      // the developer's box, at the very top, once his own account opened it
      if (kDurarOn && Cloud.I.isDev && st.numOf('devBox', 0) == 1) const DevSummaryCard(),
      // the account first: everything he keeps goes with it
      GroupCard(children: [
        if (kDurarOn)
          GroupTile(
            icon: Sf.cloud_done_rounded,
            color: const Color(0xFF8A5E24),
            title: tr('الحساب والنسخ'),
            subtitle: tr('تنتقل بياناتك إلى أي هاتف'),
            onTap: () => go(const AccountScreen()),
          )
        else
          GroupTile(
            icon: Sf.backup_rounded,
            color: const Color(0xFF8A5E24),
            title: tr('النسخ اليدوي'),
            subtitle: tr('احفظ بياناتك في ملف أو رمز واسترجعها'),
            onTap: () => go(const BackupScreen()),
          ),
        // what the app takes of the phone, and what may be given back
        if (kStorageOn) const StorageTile(),
      ]),
      // light or dark, right here; the colours and the script on a page of their own
      GroupCard(title: tr('المظهر'), children: [
        _modeTabs(st),
        GroupTile(
            icon: Sf.palette_rounded,
            color: const Color(0xFF6B4FA0),
            title: tr('الألوان والخط'),
            subtitle: '${tr(kAccents[st.accent].$1)} • ${tr('الخط')} ${ar(st.fontSize.round())}',
            onTap: () => open('الألوان والخط', const ['look'])),
      ]),
      GroupCard(title: tr('المصحف'), children: [
        GroupTile(
            icon: Sf.menu_book_rounded,
            color: const Color(0xFF8A5E24),
            title: tr('القراءة'),
            subtitle: '${st.scrollMode ? tr('تمرير عمودي') : tr('تقليب')} • ${riwayaById(st.riwaya).name}',
            onTap: () => open('القراءة', const ['read', 'riwaya'])),
        GroupTile(
            icon: Sf.headphones_rounded,
            color: const Color(0xFF2F6C8A),
            title: tr('الصوت والتلاوة'),
            subtitle: Reciters.I.current.name,
            onTap: () => open('الصوت والتلاوة', const ['audio'])),
        GroupTile(
            icon: Sf.lightbulb_rounded,
            color: const Color(0xFFB07A2A),
            title: tr('التفسير والترجمة'),
            subtitle: TafsirService.I.byId(st.tafsirId).name,
            onTap: () => open('التفسير والترجمة', const ['tafsir'])),
      ]),
      GroupCard(title: tr('التذكيرات'), children: [
        GroupTile(
            icon: Sf.notifications_active_rounded,
            color: const Color(0xFFA8433A),
            title: tr('الإشعارات'),
            // how many are on now, told before he goes in
            subtitle: activeReminders().isEmpty
                ? tr('الصلاة، والأذكار، والختمة، والحفظ والمراجعة')
                : '${tr('المفعّل الآن')}: ${countAr(activeReminders().length, 'تذكير', 'تذكيران', 'تذكيرات', 'تذكيرًا')} • ${tr('الصلاة، والأذكار، والكهف، والحفظ')}',
            onTap: () => go(const NotificationsScreen())),
        GroupTile(
            icon: Sf.event_available_rounded,
            color: const Color(0xFF2E7D6B),
            title: tr('أهدافي الأسبوعية'),
            subtitle: tr('سورة تقرؤها كل أسبوع في يومها ووقتها'),
            onTap: () => go(const WeeklyGoalsScreen())),
      ]),
      GroupCard(title: tr('عام'), children: [
        GroupTile(
            icon: Sf.language_rounded,
            color: const Color(0xFF4A5BB5),
            title: tr('اللغة والمصحف الموضوعي'),
            subtitle: kLangNative[st.lang] ?? st.lang,
            onTap: () => open('اللغة والمصحف الموضوعي', const ['lang'])),
        StatefulBuilder(
          builder: (_, set) => GroupTile(
            icon: Sf.phone_iphone_rounded,
            color: const Color(0xFF8A5E24),
            title: tr('هزّ الهاتف للإبلاغ عن خطأ'),
            subtitle: tr('خمس هزات وأنت داخل التطبيق'),
            trailing: Switch(value: Shake.on, onChanged: (v) => set(() => Shake.on = v)),
            onTap: () => set(() => Shake.on = !Shake.on),
          ),
        ),
        // a weak or full phone is drawn the light way: his to turn on or off (Android alone)
        if (Lite.canChoose)
          ValueListenableBuilder<bool>(
            valueListenable: Lite.on,
            builder: (_, lite, child) => GroupTile(
              icon: Sf.speed_rounded,
              color: const Color(0xFF2E7D6B),
              title: tr('الوضع الخفيف'),
              subtitle: tr('أسرع على الهاتف الضعيف أو الممتلئ: الزجاج الشفاف يصير لونًا ثابتًا، والحركة الزخرفية تسكن'),
              trailing: Switch(value: lite, onChanged: (v) => Lite.choose(v)),
              onTap: () => Lite.choose(!lite),
            ),
          ),
        _hintsRow(context),
      ]),
      GroupCard(title: tr('حول التطبيق'), children: _helpRows(context)),
      GroupCard(title: tr('شارك في الأجر'), children: _shareRows(context)),
      // while he searches the settings only what he searches for is there
      if (_setQ.value.trim().isEmpty) ...const [RateCard(), OurApps(), MakerSign()],
    ];
  }

  /// The colours of the app: a round face of each, its name under it, and a ring on the chosen one.
  Widget _accents(BuildContext context, AppSettings st) {
    final dark = isDark(context);
    return LayoutBuilder(builder: (context, box) {
     final w = (box.maxWidth - 20) / 3;
     return Wrap(spacing: 10, runSpacing: 10, children: [
      for (var i = 0; i < kAccents.length; i++)
        Pulse(
          low: 0.94,
          child: GestureDetector(
            onTap: () => st.accent = i,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: w,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: dark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF6F5F1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: i == st.accent ? (dark ? kAccents[i].$3 : kAccents[i].$2) : Colors.transparent, width: 2),
              ),
              child: Column(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: dark ? kAccents[i].$3 : kAccents[i].$2,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.3 : 0.9), width: 2),
                  ),
                  child: i == st.accent ? Icon(Sf.check_rounded, size: 20, color: dark ? Colors.black : Colors.white) : null,
                ),
                const SizedBox(height: 8),
                Text(tr(kAccents[i].$1), style: TextStyle(fontSize: 13.5, fontWeight: i == st.accent ? FontWeight.w800 : FontWeight.w600)),
              ]),
            ),
          ),
        ),
     ]);
    });
  }

  Widget _themeDots(BuildContext context, AppSettings st) {
    // the silver page is a face of the light one; «أبيض» keeps whichever of the two light tones he reads in
    const name = ['أبيض', 'ورقي', 'أسود', 'فضّي'];
    final now = st.silver ? 3 : st.theme.index;
    final dark = isDark(context);
    final brown = accentOf(dark);
    return Row(children: [
      for (var t = 0; t < 4; t++)
        Expanded(
          child: GestureDetector(
            onTap: () {
              if (t == 0 && st.numOf('dayTone', 0) != 2) {
                st.theme = ReadTheme.day;
              } else {
                st.face = const [0, 2, 3, 4][t];
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 5),
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
              decoration: BoxDecoration(
                color: dark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF6F5F1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: t == now ? brown : Colors.transparent, width: 2),
              ),
              child: Column(children: [
                // the mushaf's own page in that colour, very small; «أبيض» in whichever light tone he reads in
                FaceMini(t == 0 ? (st.numOf('dayTone', 0) == 1 ? 1 : 0) : const [0, 2, 3, 4][t], width: 44),
                const SizedBox(height: 8),
                Text(tr(name[t]), style: TextStyle(fontSize: 13.5, fontWeight: t == now ? FontWeight.w800 : FontWeight.w600)),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _stepper(BuildContext context, IconData icon, Color color, String title, String value, VoidCallback minus,
      VoidCallback plus) {
    return ListTile(
      leading: IconSquare(icon, color),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(onPressed: minus, icon: const Icon(Sf.remove_circle_outline_rounded)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          IconButton(onPressed: plus, icon: const Icon(Sf.add_circle_outline_rounded)),
        ],
      ),
    );
  }
}

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});
  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  final Set<String> busy = {};
  final Map<String, bool> have = {};

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    for (final r in kRiwayat) {
      have[r.id] = await RiwayaService.I.isDownloaded(r.id);
    }
    if (mounted) setState(() {});
  }

  /// The reading is brought whole, made ready in the mushaf's own place, and only then chosen.
  Future<void> _tap(Riwaya r) async {
    if (busy.isNotEmpty) return;
    setState(() => busy.add(r.id));
    try {
      final had = have[r.id] == true;
      await RiwayaService.I.download(r);
      have[r.id] = true;
      if (await MushafLayout.I.setRiwaya(r.id)) {
        AppSettings.I.riwaya = r.id;
        if (mounted && !had && r.id != 'hafs') toast(context, 'حُمّلت رواية ${r.name}');
      } else if (mounted) {
        toast(context, tr('تعذّر فتح هذه الرواية الآن، أعد المحاولة بعد قليل'));
      }
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر تحميل الرواية الآن، أعد المحاولة بعد قليل'));
    }
    if (mounted) setState(() => busy.remove(r.id));
  }

  @override
  Widget build(BuildContext context) {
    final cur = AppSettings.I.riwaya;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الروايات'))),
      body: ListView(
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              tr('المصحف بصفحاته يعمل برواية حفص. عند اختيار رواية أخرى تُعرض السور بنص تلك الرواية من «فهرس السور» في المكتبة.'),
              style: TextStyle(height: 1.7),
            ),
          ),
          for (final r in kRiwayat)
            ListTile(
              leading: Icon(cur == r.id ? Sf.radio_button_checked_rounded : Sf.radio_button_off_rounded,
                  color: kEmerald),
              title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(have[r.id] == true ? tr('جاهزة') : 'تحتاج تحميل (مرة واحدة)'),
              trailing: busy.contains(r.id)
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : have[r.id] == true
                      ? null
                      : const Icon(Sf.download_rounded),
              onTap: busy.contains(r.id) ? null : () => _tap(r),
            ),
        ],
      ),
    );
  }
}

class TafsirsScreen extends StatefulWidget {
  const TafsirsScreen({super.key});
  @override
  State<TafsirsScreen> createState() => _TafsirsScreenState();
}

class _TafsirsScreenState extends State<TafsirsScreen> {
  final Map<String, double> prog = {};
  final Map<String, bool> have = {};

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    for (final t in [...kTafsirs, ...TafsirService.I.library]) {
      have[t.id] = await TafsirService.I.isAvailableOffline(t);
    }
    if (mounted) setState(() {});
  }

  Future<void> _download(TafsirSource t) async {
    setState(() => prog[t.id] = 0);
    try {
      await TafsirService.I.download(t, (p) {
        if (mounted) setState(() => prog[t.id] = p);
      });
      have[t.id] = true;
      if (mounted) toast(context, 'حُمّل ${t.title}');
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر التحميل، تأكد من الإنترنت'));
    }
    if (mounted) setState(() => prog.remove(t.id));
  }

  Widget _row(TafsirSource t, {String? title}) {
    final cur = AppSettings.I.tafsirId;
    final ok = t.bundled || have[t.id] == true;
    return ListTile(
      leading: Icon(
          cur == t.id
              ? Sf.radio_button_checked_rounded
              : (ok || !t.remote ? Sf.radio_button_off_rounded : Sf.cloud_download_outlined),
          color: ok || !t.remote ? kEmerald : Colors.grey),
      title: Text(title ?? t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
          '${t.author} • ${t.bundled ? 'داخل التطبيق' : have[t.id] == true ? 'محمّل' : t.remote ? 'اضغط للتحميل' : kTafsirMb[t.id] != null ? 'بالإنترنت' : 'يعمل بالإنترنت'}'
          // what bringing it whole takes of the net, said before he presses
          '${!t.bundled && have[t.id] != true && kTafsirMb[t.id] != null ? ' • ${tr('تنزيله')} ${kTafsirMb[t.id]! % 1 == 0 ? kTafsirMb[t.id]!.toInt() : kTafsirMb[t.id]} ${tr('ميغا')}' : ''}',
          style: const TextStyle(fontSize: 12.5)),
      onTap: () {
        if (t.remote && !ok) {
          if (!prog.containsKey(t.id)) _download(t);
          return;
        }
        AppSettings.I.tafsirId = t.id;
        setState(() {});
      },
      trailing: t.bundled
          ? null
          : prog.containsKey(t.id)
              ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))
              : have[t.id] == true
                  ? IconButton(
                      tooltip: tr('حذف'),
                      icon: const Icon(Sf.delete_outline_rounded),
                      onPressed: () async {
                        await TafsirService.I.remove(t);
                        have[t.id] = false;
                        if (AppSettings.I.tafsirId == t.id) AppSettings.I.tafsirId = 'muyassar';
                        if (mounted) setState(() {});
                      },
                    )
                  : IconButton(
                      tooltip: tr('تحميل'), icon: const Icon(Sf.download_rounded, color: kGoldDeep), onPressed: () => _download(t)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = TafsirService.I.library;
    final langs = <String, List<TafsirSource>>{};
    for (final t in lib.where((t) => t.group == 'lang')) {
      (langs[t.langName] ??= []).add(t);
    }
    // English first, then the phone's own language, then the rest as they come
    final names = langs.keys.toList();
    final at = {for (var i = 0; i < names.length; i++) names[i]: i};
    names.sort((a, b) {
      final ra = LangPack.rank(langs[a]!.first.lang), rb = LangPack.rank(langs[b]!.first.lang);
      return ra != rb ? ra.compareTo(rb) : at[a]!.compareTo(at[b]!);
    });
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المكتبة والتفاسير'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.only(bottom: 30)),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(22, 14, 22, 4),
            child: Text(tr('اختر التفسير الأول، وحمّل ما تريد من الكتب فيظهر تحت كل آية ويعمل بلا إنترنت.'),
                style: TextStyle(height: 1.7)),
          ),
          GroupCard(title: tr('أشهر التفاسير'), children: [for (final t in kTafsirs) _row(t)]),
          GroupCard(title: tr('تفاسير للتحميل'), children: [for (final t in lib.where((t) => t.group == 'tafsir')) _row(t)]),
          GroupCard(title: tr('غريب القرآن والإعراب'), children: [for (final t in lib.where((t) => t.group == 'lugha')) _row(t)]),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Text(tr('التفسير بلغات أخرى'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          for (final n in names) GroupCard(title: n, children: [for (final t in langs[n]!) _row(t)]),
        ],
      ),
    );
  }
}

int _vTaps = 0;
int _vLast = 0;

/// Fifteen quick taps on the version open the developer's key; nothing shows before that.
Future<void> versionTap(BuildContext context) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  if (now - _vLast > 1500) _vTaps = 0;
  _vLast = now;
  if (++_vTaps < 15) return;
  _vTaps = 0;
  // the developer's own account opens his box of «درر» at once
  if (kDurarOn) {
    await Cloud.I.init();
    if (!context.mounted) return;
    if (Cloud.I.isDev) {
      // from now on his box stands at the top of the settings, until he hides it
      AppSettings.I.setNum('devBox', 1);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevBoxScreen()));
      return;
    }
  }
  final st = MajlisStore.I;
  await st.load();
  if (!context.mounted) return;
  if (st.dev) {
    toast(context, tr('خانة المطوّر مفتوحة في المقرأة'));
    return;
  }
  final c = TextEditingController();
  final code = await showDialog<String>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: Text(tr('مفتاح المطوّر')),
      content: TextField(controller: c, autofocus: true, obscureText: true, keyboardType: TextInputType.number),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('دخول'))),
      ],
    ),
  );
  if (code == null || code.isEmpty || !context.mounted) return;
  toast(context, st.unlock(code) ? 'فُتحت خانة المطوّر في المقرأة' : 'المفتاح غير صحيح');
}

final ValueNotifier<String> _setQ = ValueNotifier('');

String _plain(Widget? w) => w is Text ? (w.data ?? '') : '';

/// The words a settings row shows, as far as they can be read from it.
String _rowText(Widget w) {
  if (w is GroupTile) return '${w.title} ${w.subtitle ?? ''}';
  if (w is SwitchListTile) return '${_plain(w.title)} ${_plain(w.subtitle)}';
  if (w is ListTile) return '${_plain(w.title)} ${_plain(w.subtitle)}';
  if (w is Text) return w.data ?? '';
  return '';
}

/// A group of settings; while he searches, only its rows that carry the word remain.
Widget _grp(String title, List<Widget> children) {
  final q = normalizeAr(_setQ.value);
  if (q.isEmpty) return GroupCard(title: title, children: children);
  if (normalizeAr(title).contains(q)) return GroupCard(title: title, children: children);
  final keep = [for (final c in children) if (normalizeAr(_rowText(c)).contains(q)) c];
  if (keep.isEmpty) return const SizedBox.shrink();
  return GroupCard(title: title, children: keep);
}

/// The look the settings pages share: the list rows a little wider.
Widget settingsTheme(BuildContext context, Widget child) {
  final base = Theme.of(context);
  final brown = accentOf(isDark(context));
  return Theme(
    data: base.copyWith(
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: brown,
        thumbColor: Colors.white,
        overlayColor: brown.withValues(alpha: 0.12),
      ),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 2)),
    ),
    child: child,
  );
}

/// One part of the settings in a page of its own.
class SettingsPartScreen extends StatelessWidget {
  final String title;
  final List<String> keys;
  const SettingsPartScreen({super.key, required this.title, required this.keys});

  @override
  Widget build(BuildContext context) {
    return settingsTheme(
      context,
      Scaffold(
        appBar: GlassAppBar(title: Text(tr(title))),
        body: ListenableBuilder(
          listenable: Listenable.merge([AppSettings.I, Reciters.I]),
          builder: (context, _) => ListView(
            padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 20),
            children: [
              for (final k in keys)
                if (k == 'look')
                  ...const SettingsScreen().lookCards(context)
                else
                  GroupCard(title: keys.length > 1 ? SettingsScreen.partTitles[k] : null, children: const SettingsScreen().part(context, k)),
            ],
          ),
        ),
      ),
    );
  }
}
