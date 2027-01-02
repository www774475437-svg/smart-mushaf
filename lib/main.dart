import 'services/offline_asr.dart';
import 'services/quiet_fonts.dart';
import 'services/new_ver.dart';
import 'services/lite.dart';
import 'services/kids.dart';
import 'ui/samme_start.dart';
import 'ui/new_ver.dart';
import 'ui/kids.dart';
import 'dart:async';

import 'package:flutter/material.dart' hide MaterialPageRoute;
import 'ui/ask.dart' show wireAsk;
import 'data/browse_data.dart' show AdhkarData;
import 'ui/adhkar.dart' show AdhkarScreen, DhikrScreen;
import 'ui/page_route.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show ScrollDirection, RenderRepaintBoundary;
import 'package:path_provider/path_provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:home_widget/home_widget.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'demo.dart';
import 'data/layout.dart';
import 'data/quran.dart';
import 'data/reciters.dart';
import 'data/tafsir.dart';
import 'services/audio.dart';
import 'services/majlis_store.dart';
import 'services/lang_pack.dart';
import 'services/settings.dart';
import 'services/rate_ask.dart';
import 'services/word_timing.dart';
import 'services/store.dart';
import 'ui/durar.dart';
import 'ui/arena.dart' show arenaAnewTell;
import 'ui/books.dart' show backToMadinah;
import 'ui/car_mode.dart' show carModeOpen;
import 'ui/common.dart';
import 'services/support.dart';
import 'ui/listen_way.dart' show askListenWay;
import 'package:quick_actions/quick_actions.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'ui/welcome.dart';
import 'ui/permissions.dart';
import 'ui/hints.dart';
import 'ui/hifz.dart';
import 'services/hifz_store.dart';
import 'ui/home.dart';
import 'ui/listen.dart';
import 'ui/library.dart';
import 'ui/hifz_plan.dart';
import 'ui/khatma.dart';
import 'services/cloud.dart';
import 'services/dev_alerts.dart';
import 'services/readers.dart';
import 'services/refs.dart';
import 'services/say.dart';
import 'services/storage_map.dart';
import 'services/shake.dart';
import 'services/err_log.dart';
import 'services/push.dart';
import 'services/notices.dart';
import 'ui/notices.dart' show NoticesScreen;
import 'data/kutub.dart' show Kutub;
import 'ui/site_gate.dart';
import 'ui/umrah.dart';
import 'services/umrah_pts.dart';
import 'services/use_time.dart';
import 'services/notify.dart';
import 'services/prayer_ctl.dart';
import 'ui/majlis.dart';
import 'ui/prayer_screen.dart';
import 'ui/reader.dart';
import 'ui/car_mode.dart';
import 'services/wird_run.dart';
import 'ui/search.dart';
import 'ui/tasmee.dart';
import 'services/widget_bridge.dart';
import 'ui/invite.dart';
import 'ui/help_screen.dart' show tellByShake;
import 'ui/memorize.dart';
import 'ui/settings_screen.dart';

/// What the bar does when «الجوائز» is pressed.
void bindUmrahTab() {
  onUmrahTab = () {
    // already in sight: a second press opens no second page, and takes the one in sight back to its head
    if (umrahShown > 0) {
      final r = umrahRoute;
      if (r is ModalRoute && r.isCurrent) pageToTop(r.subtreeContext);
      return;
    }
    final r = _SectionRoute<void>(builder: (_) => const _SectionFade(child: UmrahScreen(section: true)))..pageName = 'UmrahScreen';
    // the bar stands whole as it opens
    BarRoutes.I.wholeFor(r);
    BarRoutes.navKey.currentState?.push(r);
  };
}

Future<void> main() async {
  TibyanBinding.ensure();
  // before anything of the reader's is written: is this phone new to the app? (the Umrah contest counts only new phones)
  await Refs.stamp();
  await AppSettings.I.init();
  bindUmrahTab();
  // The interface's language. On the very first opening it is the phone's own language (Arabic
  // and English are inside the app; another language waits a moment for its pack); he changes
  // it from the top of the welcome page. Store pictures are taken in Arabic unless UILANG says otherwise.
  const forced = String.fromEnvironment('UILANG');
  final firstOpen = !AppSettings.I.langSet && !AppSettings.I.seenWelcome;
  if (forced.isNotEmpty) {
    if (LangPack.has(forced)) AppSettings.I.lang = forced;
  } else if (firstOpen && !Demo.on && !AppSettings.shots) {
    AppSettings.I.lang = LangPack.device() ?? 'en';
  }
  final pack = LangPack.I.use(AppSettings.I.lang);
  WidgetsBinding.instance.addObserver(_Bright());
  // What the first page needs is brought together and not one after another, so the app opens sooner on a slow
  // phone. Only the player waits for something: for the reciters, and for the sound that plays behind the screen.
  await Future.wait([
    UserStore.I.init(),
    () async {
      await Future.wait([
        Reciters.I.init(),
        () async {
          try {
            await JustAudioBackground.init(
              androidNotificationChannelId: 'com.abualathari.smart_mushaf.audio',
              androidNotificationChannelName: 'التلاوة',
              androidNotificationOngoing: true,
            );
          } catch (_) {}
        }(),
      ]);
      JustAudioBackground.canStep = AudioCtl.I.canStepSurah;
      JustAudioBackground.onStep = AudioCtl.I.stepSurah;
      await AudioCtl.I.init();
      WordTiming.I.init();
    }(),
    TafsirService.I.init(),
    AppFonts.init(),
    // the real Apple symbols on iPhone: drawn once, before the first page shows
    SymAtlas.load().timeout(const Duration(milliseconds: 900), onTimeout: () {}),
    () async {
      try {
        await PrayerCtl.I.init();
      } catch (_) {}
    }(),
  ]);
  // what is old and temporary leaves by itself, well after the first page has settled
  Timer(const Duration(seconds: 25), StorageMap.I.sweep);
  CarWatch.start();
  WirdRun.I.load();
  Say.init();
  // the language kept on the device is read by now; a new one is given a moment to arrive
  await pack.timeout(Duration(milliseconds: forced.isNotEmpty ? 9000 : firstOpen ? 3500 : 400), onTimeout: () {});
  UseTime.I.start().then((_) {
    Cloud.arenaRecall();
    if (kDurarOn) Cloud.I.init().then((_) => Cloud.I.flushActivity());
  });
  // the app's own faults are told to its developer (what failed and where; nothing of the reader's)
  ErrLog.init().then((_) {
    if (UserStore.I.broken.isNotEmpty) ErrLog.note('لم يُقرأ جزء من تقدّم القارئ المحفوظ، فأُخذ من نسخة الأمس: ${UserStore.I.broken}', null);
  });
  if (!AppSettings.shots) {
    Lite.init();
    // a support that was begun and not finished (the bank asked, the phone was shut) is finished quietly
    Timer(const Duration(seconds: 12), SupportPay.resume);
  }
  // the section it opens on is known before the first picture is drawn
  rootTab.value = AppSettings.I.openMushaf ? kTabMushaf : kTabBrowse;
  runApp(const SmartMushafApp());
  // the phone shaken five times: the pane that tells the developer of a fault
  Shake.start(() {
    final c = BarRoutes.navKey.currentContext;
    if (c != null) tellByShake(c);
  });
  // the books he reads are read into memory while the app is idle, so opening them never stutters
  Future.delayed(const Duration(seconds: 3), () => TafsirService.I.warm(AppSettings.I.books));
  // a reader who came through someone's link is counted for him, once
  Future.delayed(const Duration(seconds: 6), () => Refs.countInstall().then((_) => maybeInvite(() => BarRoutes.navKey.currentContext)));
  // how much the app is used, for its developer (days and minutes alone; a switch in the settings stops it)
  Future.delayed(const Duration(seconds: 12), Readers.start);
  // round numbers reached by the contest and the app, for the developer's own account and no other
  Future.delayed(const Duration(seconds: 15), () {
    if (Cloud.I.isDev) DevAlerts.start();
    SupportStore.I.keepNums();
  });
  // the Umrah contest: a day of true use is counted for one who registered in it
  Future.delayed(const Duration(seconds: 9), UmrahPts.watchUse);
}

/// The phone went light or dark: the app follows when the reader asked it to.
/// A page that stands in the bar as a section does («الجوائز»): it comes and goes in its place at once, as the
/// sections do, with no growing, shrinking or dimming of what is under it.
class _SectionRoute<T> extends MaterialPageRoute<T> {
  _SectionRoute({required super.builder});
  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => Duration.zero;
  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => child;
}

/// The same coming in as the sections have when the bar goes from one to another: from a third of its strength
/// to the whole, over the ground of the app.
class _SectionFade extends StatefulWidget {
  final Widget child;
  const _SectionFade({required this.child});
  @override
  State<_SectionFade> createState() => _SectionFadeState();
}

class _SectionFadeState extends State<_SectionFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 190), value: 0.3)..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: FadeTransition(opacity: _c, child: widget.child));
}

class _Bright with WidgetsBindingObserver {
  @override
  void didChangePlatformBrightness() => AppSettings.I.poke();
}

class SmartMushafApp extends StatelessWidget {
  const SmartMushafApp({super.key});


  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final night = AppSettings.I.theme == ReadTheme.night;
        return MaterialApp(
          title: tr('تبيان القرآن'),
          debugShowCheckedModeBanner: false,
          // the interface follows the chosen language, and so does its direction
          locale: Locale(uiRtl ? 'ar' : 'en'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // The two faces of the app are made once and kept. They used to be made anew whenever any setting
          // changed; the app then took the new one for a different face and crossed over to it through a fifth of
          // a second, building every page again at each frame of it: on a weak phone that was a long catch.
          theme: buildTheme(false),
          darkTheme: buildTheme(true),
          themeMode: night ? ThemeMode.dark : ThemeMode.light,
          // night and day change at once: a slow crossing builds the whole app again at every frame of it
          themeAnimationDuration: Duration.zero,
          // a wide screen (iPad, an unfolded phone): the app keeps a phone's comfortable width in the middle
          navigatorKey: BarRoutes.navKey,
          navigatorObservers: [BarRoutes.I, ErrLog.nav, Hints.routes],
          builder: (context, nav) => Demo.on
              ? DemoFinger(child: RepaintBoundary(key: shotKey, child: _frame(context, nav)))
              : AppSettings.shots
                  ? RepaintBoundary(key: shotKey, child: _frame(context, nav))
                  : SiteGate(child: _frame(context, nav)),
          home: const Boot(),
        );
      },
    );
  }
}

class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  late Future<void> _f;
  bool _in = false;
  @override
  void initState() {
    super.initState();
    // the mark of the app stands alone for two seconds, while the mushaf is being read in
    _f = Future.wait([
      QuranData.I.load().then((_) => MushafLayout.I.load()),
      Future<void>.delayed(const Duration(milliseconds: 2000)),
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _in = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final night = AppSettings.I.theme == ReadTheme.night;
    return FutureBuilder<void>(
      future: _f,
      builder: (context, snap) {
        final done = snap.connectionState == ConnectionState.done && !snap.hasError;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          switchInCurve: Curves.easeOut,
          child: done
              ? const RootNav(key: ValueKey('root'))
              : Scaffold(
                  key: const ValueKey('boot'),
                  backgroundColor: night ? Colors.black : const Color(0xFFF4F2EC),
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedOpacity(
                          opacity: _in ? 1 : 0,
                          duration: const Duration(milliseconds: 450),
                          child: AnimatedScale(
                            scale: _in ? 1 : 0.94,
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            // the golden mushaf alone on the plain page
                            child: Image.asset('assets/images/book.png', width: 178, height: 178, filterQuality: FilterQuality.medium),
                          ),
                        ),
                        if (snap.hasError)
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Text(tr('حدث خطأ في تحميل المصحف'), style: TextStyle(color: night ? Colors.white70 : Colors.black54)),
                          ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class RootNav extends StatefulWidget {
  const RootNav({super.key});
  @override
  State<RootNav> createState() => _RootNavState();
}

class _RootNavState extends State<RootNav> with SingleTickerProviderStateMixin {
  /// The section the app starts and ends on.
  int get _home => AppSettings.I.openMushaf ? kTabMushaf : kTabBrowse;
  late int _i = _home;

  /// The section that was open when «الإعدادات» was entered: closing the settings leads back to it.
  int? _beforeSettings;

  /// The bar folded into one circle while a page is scrolled down.
  bool _small = false;

  /// The bar's shape here is told to the bar over the opened pages, and taken back from it, so the two
  /// are one bar to the eye.
  void _setSmall(bool v) {
    _small = v;
    BarRoutes.I.rootSmall.value = v;
  }

  void _onBarSmall() {
    final v = BarRoutes.I.rootSmall.value;
    if (!mounted || v == _small || _i == kTabMushaf) return;
    // «سمّع» keeps its own bar between the two circles: whatever shape the bar had over an opened page, it is
    // that bar again on the way back
    if (_i == kTabHifz) {
      if (!v) BarRoutes.I.rootSmall.value = true;
      if (!_small) {
        setState(() {
          _small = true;
          _barGen++;
        });
      }
      return;
    }
    // taken as it stands, with no folding or opening seen: the bar here is built anew in that shape
    setState(() {
      _small = v;
      _barGen++;
    });
  }

  int _barGen = 0;
  late final AnimationController _fade =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 190), value: 1);
  StreamSubscription<Uri?>? _sub;

  String? _lastErr;

  void _onAudio() {
    if (AudioCtl.I.askWay) {
      AudioCtl.I.askWay = false;
      final c = BarRoutes.navKey.currentContext;
      // never over the car's page, where nothing small may ask for the driver's eye
      if (c != null && !carModeOpen && !Demo.on && !AppSettings.shots) askListenWay(c);
    }
    final e = AudioCtl.I.error;
    if (e == _lastErr) return;
    _lastErr = e;
    if (e != null && mounted && (e.contains('الإنترنت') || e.contains('الاتصال'))) {
      showNetNotice(context);
    } else if (e != null && mounted && e.contains('غير متوفرة')) {
      // a surah the reciter has not recorded: the same notice in the middle, with a muted voice
      showNoSurahNotice(context);
    } else if (e != null && mounted) {
      // any other fault says its own reason (a phone that is full, a recording that did not open), not the network's
      showNetNotice(context, icon: e.contains('مساحة') ? Sf.error_outline_rounded : Sf.info_outline_rounded, text: tr(e));
    }
  }

  @override
  void initState() {
    super.initState();
    rootTab.value = _i;
    BarRoutes.I.rootSmall.addListener(_onBarSmall);
    navRequest.addListener(_onNav);
    AudioCtl.I.addListener(_onAudio);
    majlisVisible.addListener(_onMajlis);
    barExtra.addListener(_onMajlis);
    Lite.ask.addListener(_onLiteAsk);
    MajlisStore.I.load();
    HifzStore.I.load();
    wireAsk();
    // a touch on the reminder of the morning or the evening remembrances opens that chapter itself
    OfflineAsr.I.resumeMax();
    Notify.onDhikr = (evening) {
      AdhkarData.I.load().then((_) {
        if (!mounted) return;
        final c = AdhkarData.I.cats;
        _go(c.isEmpty ? const AdhkarScreen() : DhikrScreen(cat: c[0], dayKey: evening ? 'adhkarE' : 'adhkarM'));
      });
    };
    // a touch on the weekly reminder of «الكهف» opens the surah itself
    Notify.onKahf = () {
      if (mounted) MushafScreen.open(context, QuranData.I.surahPage(18));
    };
    Notify.init();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // a phone the parent locked on the children's road opens on it
      RateAsk.child = () => KidsStore.I.locked;
      ErrLog.section = Lite.tabName;
      // the alerts on the phone's own screen: a while after the app opens, and at once when he allows alerts
      Push.held = () => KidsStore.I.locked;
      PushLang.of = () => AppSettings.I.lang;
      Push.onHere = (t, b) => Notify.now(9100 + (t.hashCode % 400).abs(), t, b);
      Push.onOpen = (to) {
        if (!mounted) return;
        if (to == 'store') {
          NewVer.open();
        } else if (to == 'rate') {
          NewVer.open(rate: true);
        } else {
          Notices.I.refresh(force: true);
          BarRoutes.navKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => const NoticesScreen()));
        }
      };
      Notify.afterAllowed = Push.start;
      Future<void>.delayed(const Duration(seconds: 9), Push.start);
      if (!ErrLog.onTight.contains(Kutub.I.letGo)) ErrLog.onTight.add(Kutub.I.letGo);
      KidsStore.I.load().then((_) {
        if (mounted) openKidsIfLocked(context);
      });
      // a reader on an old version is told that a new one is out
      if (!AppSettings.shots && !Demo.on) {
        NewVer.check().then((_) async {
          if (mounted) await remindNewVer(context);
          // a phone with almost no room left is told, once in a while, that this slows it
          if (mounted) remindLowRoom(context);
        });
      }
      if (Demo.on) {
        Demo.shoot = (n) => _saveShot(n, ratio: MediaQuery.of(context).devicePixelRatio);
        Demo.run(_show);
      } else if (AppSettings.shots) {
        _shots();
      } else {
        // the place and the alerts, each explained in the app's own words before the phone asks
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) maybeAskFirstPermissions(context);
        });
        Hints.followTabs(context);
        // the developer's word after he begins «ميدان الحفظ» anew, once, to those who took part before
        Future.delayed(const Duration(seconds: 7), () {
          if (mounted && !carModeOpen) arenaAnewTell(context);
        });
        // the prizes' page made ready while the app is at rest
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted) warmUmrah(context);
        });
        // the phone's own rating card, on its days only, a while after the app has opened
        Future.delayed(const Duration(seconds: 40), () {
          if (mounted) RateAsk.maybe();
        });
      }
    });
    if (WidgetBridge.supported) {
      WidgetBridge.init();
      HomeWidget.initiallyLaunchedFromHomeWidget().then((u) {
        if (u != null) _fromWidget(u);
      }).catchError((_) {});
      _sub = HomeWidget.widgetClicked.listen(_fromWidget, onError: (_) {});
    }
    // a long press on the app's icon on the iPhone: the quick doors listed in its menu
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        const QuickActions().initialize((t) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _fromWidget(Uri.parse(t == 'page' ? 'smartmushaf://page' : 'smartmushaf://open?to=$t'));
          });
        });
      } catch (_) {}
    }
  }

  /// For the store pictures (--dart-define=SHOTS=1): the main sections one after another, 12 seconds each.
  Future<void> _shots() async {
    for (final t in [kTabMushaf, kTabBrowse, kTabListen, kTabLibrary]) {
      if (!mounted) return;
      _show(t);
      // ignore: avoid_print
      print('SHOT $t');
      await Future.delayed(const Duration(seconds: 8));
      await _saveShot('shot_$t');
      await Future.delayed(const Duration(seconds: 2));
    }
  }

  /// Shows a section in its place: the bar stays where it is and the page fades in.
  void _show(int i) {
    if (!mounted) return;
    // «المقرأة» is one of the pages of «سمّع» while it is out of the app's bar, a sister of the other three (asked
    // 2027-01-02: no way out at its top, its top buttons where theirs are, and the section's bar sliding to it as
    // to them). Asked for from anywhere, it is «سمّع» on that page.
    if (i == kTabMajlis && !kMajlisInBar) {
      if (!kMajlisOn) return;
      if (hifzShown.contains(kHifzMajlis)) hifzTab.value = kHifzMajlis;
      Navigator.of(context).popUntil((r) => r.isFirst);
      i = kTabHifz;
    }
    if (i == _i) {
      if (i == kTabHifz) {
        if (!_small) setState(() => _setSmall(true));
      } else if (_small) {
        setState(() => _setSmall(false));
      }
      return;
    }
    if (i == kTabSettings) _beforeSettings = _i;
    // into the mushaf: this bar stays for the flight of its lens, then gives its place to the mushaf's own,
    // which stands in the same place and shape, so the bar is never seen leaving and coming back
    _holdT?.cancel();
    rootBarHold.value = i == kTabMushaf;
    if (i == kTabMushaf) {
      _holdT = Timer(const Duration(milliseconds: 460), () {
        rootBarHold.value = false;
        if (mounted) setState(() {});
      });
    }
    _foldT?.cancel();
    setState(() {
      _i = i;
      // «سمّع» opens with the app's bar folded to its circle, and its own bar beside it (asked 2027-01-01)
      _setSmall(i == kTabHifz);
    });
    rootTab.value = i;
    _fade.forward(from: 0.3);
    // the first time «سمّع» is opened: its few questions, then the strongest model is brought (asked 2027-01-01)
    if (i == kTabHifz) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // not over «المقرأة»: one who came for it is not met by the questions of «سمّع» (they wait for its other pages)
        if (mounted && _i == kTabHifz && hifzTab.value != kHifzMajlis) SammeStart.maybe(context);
      });
    }
  }

  Timer? _holdT, _foldT;

  /// A press on one of the four places of the bar of «سمّع»: that page; the open one goes back to its head.
  void _hifzPage(int i) {
    if (i == hifzTab.value) {
      pageToTop(_at[kTabHifz].currentContext);
    } else {
      hifzTab.value = i;
    }
  }

  void _onMajlis() {
    if (!mounted) return;
    if (!kMajlisInBar && _i == kTabMajlis) _i = _home;
    setState(() {});
  }

  void _onNav() {
    final i = navRequest.value;
    if (i == null || !mounted) return;
    navRequest.value = null;
    _show(i);
  }

  /// The drawing lagged on this phone: he is asked whether to turn the light way on.
  void _onLiteAsk() {
    if (Lite.ask.value && mounted) askLite(context);
  }

  @override
  void dispose() {
    BarRoutes.I.rootSmall.removeListener(_onBarSmall);
    navRequest.removeListener(_onNav);
    AudioCtl.I.removeListener(_onAudio);
    majlisVisible.removeListener(_onMajlis);
    barExtra.removeListener(_onMajlis);
    Lite.ask.removeListener(_onLiteAsk);
    _sub?.cancel();
    _holdT?.cancel();
    _foldT?.cancel();
    _fade.dispose();
    super.dispose();
  }

  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  /// A tap on a home-screen widget opens the matching place in the app.
  void _fromWidget(Uri? u) {
    if (u == null || !mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    final lp = UserStore.I.lastPage.clamp(1, 604);
    // a quote shared by its link (tibyanalquran.com/d/…, then smartmushaf://d/…)
    if (u.host == 'd' && u.pathSegments.isNotEmpty) {
      final id = u.pathSegments.first;
      if (kDurarOn) {
        _show(kTabDurar);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openDurraById(context, id, () {});
        });
      }
      return;
    }
    if (u.host == 'page') {
      final n = int.tryParse(u.queryParameters['n'] ?? '') ?? lp;
      final g = int.tryParse(u.queryParameters['g'] ?? '');
      MushafScreen.open(context, n.clamp(1, 604), flashG: g);
      return;
    }
    switch (u.queryParameters['to']) {
      case 'pr':
        _go(const PrayerScreen());
        break;
      case 'kh':
        _go(const KhatmaScreen());
        break;
      case 'hf':
        _go(const HifzPlanScreen());
        break;
      case 'ts':
        _go(TasmeeScreen(page: lp));
        break;
      case 'rv':
        _go(const MemorizeScreen());
        break;
      case 'mj':
        if (kMajlisOn) _show(kTabMajlis);
        break;
      case 'pl':
        final ids = QuranData.I.pageAyahs[lp];
        if (ids.isNotEmpty) {
          AudioCtl.I.playRange(ids.first, QuranData.I.surahEndG(QuranData.I.ayahs[ids.first].s), continueAfter: true);
        }
        MushafScreen.open(context, lp);
        break;
      default:
        MushafScreen.open(context, lp);
    }
  }

  /// The sections' own pages, by their places in the bar.
  final _at = [for (var k = 0; k < 9; k++) GlobalKey()];
  int _openedAt = 0;

  /// A press on the bar: another section opens; the mark of the open one takes its page back to its head (not the
  /// mushaf's). Two quick presses on the small circle do the same, whatever mark comes under the finger as the bar
  /// opens.
  void _press(int i) {
    final twice = DateTime.now().millisecondsSinceEpoch - _openedAt < 500;
    if (_i != kTabMushaf && (i == _i || twice)) {
      if (_i == kTabHifz) {
        // the mark of «سمّع» pressed while the app's bar is open over it: its own bar comes back
        _foldT?.cancel();
        if (!_small) setState(() => _setSmall(true));
      } else if (_small) {
        setState(() => _setSmall(false));
      }
      pageToTop(_at[_i].currentContext);
      return;
    }
    _show(i);
  }

  bool _onScroll(UserScrollNotification n) {
    if (_i == kTabMushaf || n.metrics.axis != Axis.vertical) return false;
    // in «سمّع» the app's bar is only a visitor: the page moves, and the section's own bar is back
    if (_i == kTabHifz) {
      if (!_small && n.direction != ScrollDirection.idle) {
        _foldT?.cancel();
        setState(() => _setSmall(true));
      }
      return false;
    }
    if (!AppSettings.I.navShrink) return false;
    if (n.direction == ScrollDirection.reverse && !_small && n.metrics.pixels > 30) {
      setState(() => _setSmall(true));
    } else if (n.direction == ScrollDirection.forward && _small) {
      setState(() => _setSmall(false));
    }
    return false;
  }

  /// The mushaf has its own bar, so the room this bar takes below is never its concern. While this bar
  /// is held over it for the flight of the lens (on the way in from another section), the page would
  /// otherwise be told that a whole bar stands under it: it rose by that much, and came down again when
  /// the hold ended. It is always given the bottom edge of the screen itself.
  Widget _ownBar(Widget w) {
    final out = MediaQuery.of(context);
    return Builder(builder: (c) {
      final m = MediaQuery.of(c);
      return MediaQuery(
        data: m.copyWith(padding: m.padding.copyWith(bottom: out.padding.bottom), viewPadding: m.viewPadding.copyWith(bottom: out.viewPadding.bottom)),
        child: w,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      Wide(child: HomeScreen(onTab: _show)),
      const Wide(child: ListenScreen()),
      const Wide(child: MajlisScreen()),
      const Wide(child: LibraryScreen()),
      const Wide(child: SettingsScreen()),
      _ownBar(MushafScreen(page: UserStore.I.lastPage.clamp(1, 604), embedded: true)),
      kDurarOn ? const Wide(child: DurarScreen()) : const SizedBox.shrink(),
      // «الجوائز» is a page opened over the sections, not one of them: its place here stays empty
      const SizedBox.shrink(),
      Wide(child: HifzScreen(onTab: _show)),
    ];
    return PopScope(
      canPop: _i == _home,
      onPopInvokedWithResult: (did, _) {
        // «درر» is entered from «المكتبة», and the way back from it leads there
        // and the way back from «الإعدادات» leads to the section it was entered from
        if (!did) {
          final back = _i == kTabSettings ? _beforeSettings : null;
          _show(_i == kTabDurar && !kDurarInBar ? kTabLibrary : (back != null && back != kTabSettings ? back : _home));
        }
      },
      child: Scaffold(
        extendBody: true,
        body: NotificationListener<UserScrollNotification>(
          onNotification: _onScroll,
          child: FadeTransition(
            opacity: _fade,
            // only the section shown takes part when its top marks go over to an opened page.
            // And only the section shown moves: the sections behind it are kept as they were left, but their
            // motion rests until they are shown again. Before, the motion that never ends on «تصفح» (its
            // drifting colours and rings) went on behind the mushaf, and so the whole screen was drawn again
            // sixty times a second while a page was only being read. The mushaf alone keeps moving when
            // behind, so that it still follows the reciter's voice to its page.
            child: IndexedStack(index: _i, children: [
              for (var k = 0; k < pages.length; k++) TickerMode(enabled: k == _i || k == kTabMushaf, child: HeroMode(enabled: k == _i, child: KeyedSubtree(key: _at[k], child: pages[k]))),
            ]),
          ),
        ),
        // inside the mushaf the bar belongs to the page itself, so it can leave with the other bars
        bottomNavigationBar: _i == kTabMushaf && !rootBarHold.value
            ? null
            : SafeArea(
                // while a page is open over the sections, the bar over the pages stands in this one's
                // place: this one is not drawn then, so it is never seen moving back with its page
                child: ValueListenableBuilder<bool>(
                  valueListenable: BarRoutes.I.show,
                  builder: (context, over, bar) => IgnorePointer(ignoring: over, child: Opacity(opacity: over ? 0 : 1, child: bar)),
                  child: NavPill(
                    key: ValueKey('rootBar$_barGen'),
                    selected: _i,
                    collapsed: _small,
                    onExpand: () {
                      _openedAt = DateTime.now().millisecondsSinceEpoch;
                      setState(() => _setSmall(false));
                      // over «سمّع» the app's bar opens for a while, then gives the place back to the section's own
                      _foldT?.cancel();
                      if (_i == kTabHifz) {
                        _foldT = Timer(const Duration(seconds: 6), () {
                          if (mounted && _i == kTabHifz && !_small) setState(() => _setSmall(true));
                        });
                      }
                    },
                    onSub: _i == kTabHifz ? _hifzPage : null,
                    onTap: _press,
                    onSearch: () => _go(const SearchScreen()),
                    onMic: () => _go(TasmeeScreen(page: UserStore.I.lastPage.clamp(1, 604), autoStart: true, fromMushaf: true)),
                  ),
                ),
              ),
      ),
    );
  }
}


/// The bar at the bottom over every page opened above the main sections: it stays where it is,
/// draws small when the page is scrolled down, and stands aside over dialogs and while typing.
class _WithBar extends StatelessWidget {
  final Widget child;
  const _WithBar({required this.child});

  static const double _h = 76;

  bool _onScroll(UserScrollNotification n) {
    final b = BarRoutes.I;
    if (!b.show.value || n.metrics.axis != Axis.vertical || !AppSettings.I.navShrink) return false;
    // over the pages of «سمّع» the section's own places stay in the bar: scrolling does not open the app's bar there
    if (rootTab.value == kTabHifz && !b.topSolo && !b.topWhole) {
      if (!b.small.value && n.direction == ScrollDirection.reverse) b.small.value = true;
      return false;
    }
    if (n.direction == ScrollDirection.reverse && !b.small.value && n.metrics.pixels > 30) {
      b.small.value = true;
    } else if (n.direction == ScrollDirection.forward && b.small.value && !b.pinnedSmall) {
      b.small.value = false;
    }
    return false;
  }

  void _push(Widget w) => BarRoutes.navKey.currentState?.push(MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final b = BarRoutes.I;
    return ValueListenableBuilder<bool>(
      valueListenable: b.show,
      builder: (context, shown, _) {
        final mq = MediaQuery.of(context);
        final typing = mq.viewInsets.bottom > 0;
        final on = shown && !typing;
        // the bar gives way to the keyboard with a short slide; as pages open and close it does not
        // move at all: it is simply there, in the place and shape of the sections' own bar
        final slide = typing ? const Duration(milliseconds: 220) : Duration.zero;
        final fade = typing ? const Duration(milliseconds: 180) : Duration.zero;
        // the opened page ends above the bar, as the main sections do
        final page = on
            ? MediaQuery(
                data: mq.copyWith(
                  padding: mq.padding.copyWith(bottom: mq.padding.bottom + _h),
                  viewPadding: mq.viewPadding.copyWith(bottom: mq.viewPadding.bottom + _h),
                ),
                child: child,
              )
            : child;
        return Stack(children: [
          Positioned.fill(child: NotificationListener<UserScrollNotification>(onNotification: _onScroll, child: page)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: mq.padding.bottom + _h + 40,
            child: IgnorePointer(
              ignoring: !on,
              child: AnimatedSlide(
                offset: on ? Offset.zero : const Offset(0, 1),
                duration: slide,
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: on ? 1 : 0,
                  duration: fade,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Overlay(
                      clipBehavior: Clip.none,
                      initialEntries: [
                        OverlayEntry(
                          builder: (context) => Align(
                            alignment: Alignment.bottomCenter,
                            child: SafeArea(
                              top: false,
                              child: ValueListenableBuilder<bool>(
                                valueListenable: b.small,
                                builder: (context, small, _) => ValueListenableBuilder<int>(
                                  valueListenable: rootTab,
                                  builder: (context, tab, _) => ValueListenableBuilder<bool>(
                                   valueListenable: b.solo,
                                   // while the prizes' page is in sight the bar marks its place, as it does a section's
                                   builder: (context, solo, _) => ValueListenableBuilder<bool>(
                                    valueListenable: umrahOpen,
                                    builder: (context, prizes, _) => NavPill(
                                    key: ValueKey(b.gen),
                                    selected: prizes ? kTabUmrah : tab,
                                    collapsed: small,
                                    solo: solo,
                                    onExpand: () {
                                      _overOpenedAt = DateTime.now().millisecondsSinceEpoch;
                                      b.small.value = false;
                                      // over a page with its own tools the bar opens for a moment, then folds again
                                      if (b.topSolo) {
                                        Future.delayed(const Duration(seconds: 5), () {
                                          if (b.topSolo) b.small.value = true;
                                        });
                                      } else if (tab == kTabHifz) {
                                        // over a page of «سمّع» the app's bar opens for a while, then the section's own comes back
                                        Future.delayed(const Duration(seconds: 6), () {
                                          if (b.show.value && rootTab.value == kTabHifz && !b.topWhole) b.small.value = true;
                                        });
                                      }
                                    },
                                    // the places of «سمّع» stay under its opened pages (asked 2027-01-01: «الأزرار لا تختفي»):
                                    // a press goes back to the section, on that page of it
                                    onSub: tab == kTabHifz && !solo
                                        ? (i) {
                                            hifzTab.value = i;
                                            BarRoutes.navKey.currentState?.popUntil((r) => r.isFirst);
                                          }
                                        : null,
                                    onTap: (i) {
                                      // two quick presses on the small circle over the prizes' page: back to its head
                                      if (prizes && DateTime.now().millisecondsSinceEpoch - _overOpenedAt < 500) {
                                        onUmrahTab?.call();
                                        return;
                                      }
                                      // two quick taps on the mushaf's icon: مصحف المدينة itself again,
                                      // whatever book or reading was open in its place
                                      if (i == kTabMushaf) {
                                        final now = DateTime.now().millisecondsSinceEpoch;
                                        final twice = now - _mushafTapMs < 450;
                                        _mushafTapMs = twice ? 0 : now;
                                        if (twice) {
                                          backToMadinah().then((did) {
                                            if (did && context.mounted) toast(context, tr('عدت إلى مصحف المدينة'));
                                          });
                                          return;
                                        }
                                      }
                                      // from the prizes' page another section takes its place at once, as between two
                                      // sections: the page does not shrink away over a dark ground
                                      final pr = umrahRoute, nav = BarRoutes.navKey.currentState;
                                      if (prizes && pr != null && nav != null && pr.isActive && pr.isCurrent) {
                                        nav.removeRoute(pr);
                                        navRequest.value = i;
                                        return;
                                      }
                                      if (i == tab && small) {
                                        b.small.value = false;
                                        return;
                                      }
                                      b.toTab(i);
                                    },
                                    onSearch: () => _push(const SearchScreen()),
                                    onMic: () => _push(TasmeeScreen(page: UserStore.I.lastPage.clamp(1, 604), autoStart: true, fromMushaf: true)),
                                   ),
                                   ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// What the navigator shows, kept to a phone's comfortable width on a wide screen.
Widget _frame(BuildContext context, Widget? nav) => ValueListenableBuilder<int>(
      valueListenable: wholeScreen,
      builder: (context, whole, _) => _framed(context, nav, whole > 0),
    );

/// One place in the tree for the app whether it is framed or not, so nothing in it starts again when
/// the screen turns or a page takes the whole of it.
final _framedKey = GlobalKey();

Widget _framed(BuildContext context, Widget? nav, bool whole) {
  // the app takes the whole screen, a tablet's too: the mushaf fills it (two pages when it lies on its
  // side), and each page of lists keeps a comfortable width of its own (Wide)
  if (nav == null) return const SizedBox.shrink();
  // a phone set to very large letters (seen on a Samsung, 2027-01-01: the hint filled a third of the page and the
  // names in the bar touched one another): the app's own letters grow with the phone's, but only a little, so its
  // bars and cards keep their shape. The books and the mushaf have their own sizes, set by the reader.
  final mq = MediaQuery.of(context);
  return KeyedSubtree(
    key: _framedKey,
    child: MediaQuery(
      data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.12)),
      child: _WithBar(child: nav),
    ),
  );
}

/// The whole app as one picture, for the store pictures (SHOTS=1 only).
final shotKey = GlobalKey();

Future<void> _saveShot(String name, {double ratio = 3.0}) async {
  try {
    final b = shotKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return;
    final img = await b.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = await getApplicationDocumentsDirectory();
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SAVED ${dir.path}/$name.png');
  } catch (e) {
    // ignore: avoid_print
    print('SHOT FAILED $e');
  }
}

/// When the mushaf's icon in the bar was last tapped (two quick taps go back to مصحف المدينة).
int _mushafTapMs = 0;

/// When the small circle over an opened page was last opened into the bar.
int _overOpenedAt = 0;
