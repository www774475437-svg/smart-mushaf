import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config.dart';
import 'screens/fatwa_screen.dart';
import 'screens/lists.dart';
import 'screens/panel_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/shell.dart';
import 'services/audio_center.dart';
import 'services/auth.dart';
import 'services/day_stats.dart';
import 'services/notifications.dart';
import 'services/prayer.dart';
import 'services/prefs.dart';
import 'services/push.dart';
import 'theme.dart';
import 'ui/sf.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SymAtlas.load();
  await Prefs.I.load();
  try {
    await AudioCenter.init();
  } catch (e) {
    debugPrint('audio: $e');
  }
  runApp(const App());
  Push.I.onOpen = openPlace;
  unawaited(Auth.I.init().then((_) => Push.I.load()));
  unawaited(_links());
  Future.delayed(const Duration(seconds: 4), () async {
    await DailyNotifications.init();
    await DayStats.I.load();
    await Prayer.instance.load();
    await Prayer.instance.scheduleAlerts();
  });
  AppLifecycleListener(onResume: () => unawaited(Auth.I.refresh()));
}

/// ما يفتحه الإشعار: فتوى، أو أسئلتي، أو اللوحة، أو محادثة.
void openPlace(String open) {
  final n = navKey.currentState;
  if (n == null) {
    Future.delayed(const Duration(milliseconds: 700), () => navKey.currentState == null ? null : openPlace(open));
    return;
  }
  final p = open.split(':'), id = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
  void tab(String t) {
    n.popUntil((r) => r.isFirst);
    Shell.tab.value = t;
  }

  if (p[0] == 'fatwa' && id > 0) n.push(MaterialPageRoute(builder: (_) => FatwaScreen(id)));
  if (p[0] == 'mine') {
    Shell.askPart.value = 1;
    tab('ask');
  }
  if (p[0] == 'panel') tab('panel');
  if (p[0] == 'chat' && id > 0) n.push(MaterialPageRoute(builder: (_) => ChatScreen(id: id, name: 'المحادثة')));
}

Future<void> _links() async {
  if (kIsWeb) return;
  void go(Uri u) {
    final s = u.scheme == 'ajwiba' ? [u.host, ...u.pathSegments] : u.pathSegments;
    if (s.isEmpty || navKey.currentState == null) return;
    final n = navKey.currentState!, id = s.length > 1 ? int.tryParse(s[1]) : null;
    if (s[0] == 'f' && id != null) n.push(MaterialPageRoute(builder: (_) => FatwaScreen(id)));
    if (s[0] == 'sheikh' && s.length > 1) n.push(MaterialPageRoute(builder: (_) => SheikhScreen(slug: s[1])));
    if (s[0] == 'invite' && RegExp(r'^[0-9a-f]{48}$').hasMatch(u.fragment)) n.push(MaterialPageRoute(builder: (_) => InviteScreen(u.fragment)));
  }

  try {
    final l = AppLinks();
    final first = await l.getInitialLink();
    if (first != null) Future.delayed(const Duration(milliseconds: 600), () => go(first));
    l.uriLinkStream.listen((u) => u == first ? null : go(u));
  } catch (_) {}
}

class _Glide extends MaterialScrollBehavior {
  const _Glide();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics(parent: RangeMaintainingScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Prefs.I,
        builder: (context, _) => MaterialApp(
          navigatorKey: navKey,
          title: AppConfig.name,
          debugShowCheckedModeBanner: false,
          scrollBehavior: const _Glide(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          theme: buildTheme(Brightness.light, kUiFont),
          darkTheme: buildTheme(Brightness.dark, kUiFont),
          themeMode: Prefs.I.mode,
          builder: (context, child) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
                value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent, systemNavigationBarContrastEnforced: false),
                child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: child!));
          },
          home: const Shell(),
        ),
      );
}
