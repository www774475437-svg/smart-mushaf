import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:flutter/material.dart' as mat show Icon;
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderProxyBox;
import 'package:flutter/services.dart';

import '../data/layout.dart';
import '../data/quran.dart' show QuranData;
import 'chroma_page.dart';
import 'sf.dart';
export 'sf.dart';
import '../services/majlis_store.dart' show majlisVisible;
import '../services/promo.dart';
import '../services/lite.dart';
import '../services/settings.dart';

const kEmerald = Color(0xFF8A5E24); // once a green; the app's brown now, so nothing is left green
const kEmeraldDark = Color(0xFF5E3F18);
const kGold = Color(0xFFC9A24A);
const kGoldDeep = Color(0xFFA8832F);

const List<Color> kHighlightColors = [
  Color(0xFFFFD970),
  Color(0xFF8FD6A9),
  Color(0xFF93C2F0),
  Color(0xFFF2A0A0),
];

/// Any text with its digits written in Arabic.
String arText(String s) => s;

/// The numbers of the app are written 1 2 3 everywhere (the mushaf page keeps its own marks).
String ar(int n) => n.toString();

/// A count said as Arabic says it: «صفحة واحدة»، «صفحتان»، «5 صفحات»، «23 صفحةً»، «100 صفحة».
/// [one] the lone word (صفحة), [two] its dual (صفحتان), [few] its plural (صفحات), [many] the word after
/// eleven and above (صفحةً). [fem] for a feminine word, so one is «واحدة». In another language the
/// number stands before the translated word.
String countAr(int n, String one, String two, String few, String many, {bool fem = false}) {
  if (AppSettings.I.lang != 'ar') return '${ar(n)} ${tr(n == 1 ? one : few)}';
  if (n == 1) return '$one ${fem ? 'واحدة' : 'واحد'}';
  if (n == 2) return two;
  final m = n % 100;
  if (n == 0 || (m >= 3 && m <= 10)) return '${ar(n)} $few';
  if (m >= 11) return '${ar(n)} $many';
  return '${ar(n)} $one';
}

class PageColors {
  final Color bg, text, accent, frame, bar, soft;
  const PageColors(this.bg, this.text, this.accent, this.frame, this.bar, this.soft);
}

PageColors pageColors(ReadTheme t) {
  switch (t) {
    case ReadTheme.day:
      // the day page is the warm sugar white by default; the app's earlier white stays as a choice («أبيض»)
      if (AppSettings.I.numOf('dayTone', 0) == 1) {
        // plain white paper, black letters: clearly apart from the warm sugar of «نهاري»
        return const PageColors(Color(0xFFFFFFFF), Color(0xFF111111), Color(0xFFA8832F), Color(0xFFC9A24A),
            Color(0xFFFFFFFF), Color(0xFFF2F2F4));
      }
      if (AppSettings.I.silver) {
        // «فضّي»: the paper, the black and the greys are those of the picture he sent (2026-12-28)
        return const PageColors(Color(0xFFFBFAF9), Color(0xFF080808), Color(0xFF5F5F5F), Color(0xFF8E8E8E),
            Color(0xFFFFFFFF), Color(0xFFECECEC));
      }
      return const PageColors(Color(0xFFFFFBF7), Color(0xFF1C1810), Color(0xFFA8832F), Color(0xFFC9A24A),
          Color(0xFFFFFFFF), Color(0xFFF3EEDF));
    case ReadTheme.paper:
      return const PageColors(Color(0xFFF4EAD2), Color(0xFF2D2316), Color(0xFF94701F), Color(0xFFB8913F),
          Color(0xFFF1E5C8), Color(0xFFE9DCBC));
    case ReadTheme.night:
      return const PageColors(Color(0xFF000000), Color(0xFFF4F1EA), Color(0xFFD6B55E), Color(0xFF7D6731),
          Color(0xFF121214), Color(0xFF1A1A1C));
  }
}

/// Our own ornament in silver: the same drawing, its gold turned to a light grey.
Widget silvered(Widget ornament) => ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0.257, 0.505, 0.098, 0, 34,
        0.257, 0.505, 0.098, 0, 34,
        0.257, 0.505, 0.098, 0, 34,
        0, 0, 0, 1, 0,
      ]),
      child: ornament,
    );

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// The colours the reader may give the app: the name, its tone on light pages and on dark ones.
const List<(String, Color, Color)> kAccents = [
  ('الأصلي', Color(0xFF8A5E24), Color(0xFFD2B27A)),
  ('الكحلي', Color(0xFF26386B), Color(0xFFA3B4EA)),
  ('العنّابي', Color(0xFF7A2F3E), Color(0xFFE3A6B1)),
  ('الفيروزي', Color(0xFF1F6F78), Color(0xFF8FD0D6)),
  ('البنفسجي', Color(0xFF5B4A8A), Color(0xFFBDB0E8)),
  ('الرمادي', Color(0xFF4F5B66), Color(0xFFB7C3CE)),
];
Color accentOf(bool dark) {
  final a = kAccents[AppSettings.I.accent];
  return dark ? a.$3 : a.$2;
}

final Map<(bool, int, String), ThemeData> _themes = {};

/// The app's look by day or by night. Made once for each and kept: making it is heavy, and a page that made it anew
/// with every word heard (the tasmee) redrew everything on it each time (2026-12-30).
ThemeData buildTheme(bool dark) => _themes[(dark, AppSettings.I.accent, uiFont)] ??= _makeTheme(dark);

ThemeData _makeTheme(bool dark) {
  final bg = dark ? const Color(0xFF000000) : const Color(0xFFF2F2F7); // the grey of the phone's settings
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF8A7A5E),
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    // the app's accent is its warm brown; green is kept for what is right or done
    primary: accentOf(dark),
    secondary: kGold,
    surface: dark ? const Color(0xFF101012) : Colors.white,
    // the seed leaves a breath of green in these; they are the plain greys of the page instead
    surfaceContainerLowest: dark ? const Color(0xFF000000) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF0B0B0D) : const Color(0xFFF2F2F7),
    surfaceContainer: dark ? const Color(0xFF111113) : const Color(0xFFEFEFF4),
    surfaceContainerHigh: dark ? const Color(0xFF17171A) : const Color(0xFFEAEAEF),
    surfaceContainerHighest: dark ? const Color(0xFF1E1E22) : const Color(0xFFE4E4EA),
    secondaryContainer: accentOf(dark).withValues(alpha: dark ? 0.26 : 0.14),
    onSecondaryContainer: dark ? Colors.white : const Color(0xFF2A2318),
    primaryContainer: accentOf(dark).withValues(alpha: dark ? 0.30 : 0.16),
    onPrimaryContainer: dark ? Colors.white : const Color(0xFF2A2318),
    tertiary: kGoldDeep,
    outline: dark ? const Color(0xFF6C6C70) : const Color(0xFF8E8E93),
    outlineVariant: dark ? const Color(0xFF3A3A3C) : const Color(0xFFD1D1D6),
    onSurfaceVariant: dark ? const Color(0xFFB9B9BE) : const Color(0xFF5C5C61),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: uiFont,
    // the marks of respect that the newer Unicode writes as one letter (﵀ ﵁ ﷿ …) are not in the app's
    // letters nor in the phone's, and showed as a boxed question mark in the books: these letters have them
    fontFamilyFallback: const ['NotoNaskh', 'Tajawal', 'Scheherazade', 'Lateef'],
    scaffoldBackgroundColor: bg,
    // one family of shapes for the whole app: clean rounded faces with a soft shadow, the word in
    // the app's green; the same in every page
    // the iPhone's own page slide on both phones, with its swipe back from the edge
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CardPageTransitions(),
      TargetPlatform.iOS: CardPageTransitions(),
    }),
    // every box the reader writes in: the same soft white pill, on every page
    textSelectionTheme: TextSelectionThemeData(cursorColor: accentOf(dark), selectionHandleColor: accentOf(dark)),
    // the little names that show on a long press of a button: written in the Ruqaa hand, bold,
    // the same in every page
    tooltipTheme: TooltipThemeData(
      textStyle: const TextStyle(fontFamily: 'Ruqaa', fontWeight: FontWeight.w700, fontSize: 19, height: 1.25, color: Colors.white),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 9),
      decoration: BoxDecoration(
        color: dark ? const Color(0xF0303033) : const Color(0xF02A2118),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white.withValues(alpha: 0.07) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: dark ? Colors.white10 : const Color(0x12000000))),
      // writing in a box keeps it calm: a faint edge in the app's colour, not a dark ring
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: accentOf(dark).withValues(alpha: dark ? 0.35 : 0.22), width: 1)),
      hintStyle: TextStyle(color: dark ? Colors.white38 : const Color(0xFFA49E92), fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: dark ? Colors.white60 : const Color(0xFF8C8577)),
      prefixIconColor: dark ? Colors.white54 : const Color(0xFF8C8577),
      suffixIconColor: dark ? Colors.white54 : const Color(0xFF8C8577),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: dark ? const Color(0xFFF2F2F2).withValues(alpha: 0.92) : const Color(0xFF1F1B14).withValues(alpha: 0.90),
            foregroundColor: dark ? Colors.black : Colors.white,
            disabledBackgroundColor: dark ? const Color(0xFF1C1C1E) : const Color(0xFFE4E4EA),
            elevation: 0,
            minimumSize: const Size(64, 48),
            shape: const StadiumBorder(),
            textStyle: TextStyle(fontFamily: uiFont, fontWeight: FontWeight.w800, fontSize: 14.5))),
    elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
            backgroundColor: dark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.78),
            foregroundColor: scheme.primary,
            elevation: 1.5,
            shadowColor: Colors.black.withValues(alpha: 0.22),
            shape: const StadiumBorder(),
            textStyle: TextStyle(fontFamily: uiFont, fontWeight: FontWeight.w800, fontSize: 14.5))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            backgroundColor: dark ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.72),
            foregroundColor: dark ? Colors.white : const Color(0xFF2A2318),
            minimumSize: const Size(64, 46),
            side: BorderSide(color: dark ? Colors.white12 : const Color(0x1F000000)),
            shape: const StadiumBorder(),
            textStyle: TextStyle(fontFamily: uiFont, fontWeight: FontWeight.w700, fontSize: 14.5))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: const StadiumBorder(), textStyle: TextStyle(fontFamily: uiFont, fontWeight: FontWeight.w700, fontSize: 14))),
    switchTheme: SwitchThemeData(
      // the phone's own switch: a full white knob on a green or a grey track
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      thumbIcon: const WidgetStatePropertyAll(mat.Icon(Sf.circle, color: Colors.transparent)),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? accentOf(dark) : (dark ? Colors.white24 : const Color(0xFFE3E3E8))),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackOutlineWidth: const WidgetStatePropertyAll(0),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: dark ? Colors.white12 : const Color(0xFFE6E1D6),
      thumbColor: Colors.white,
      overlayColor: scheme.primary.withValues(alpha: 0.10),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12, elevation: 3, pressedElevation: 6),
      trackHeight: 6,
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    ),
    chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        backgroundColor: dark ? const Color(0xFF2C2C2E) : const Color(0xFFE9E9EE),
        surfaceTintColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        side: BorderSide.none,
        labelStyle: TextStyle(fontFamily: uiFont, fontSize: 13, fontWeight: FontWeight.w600, color: dark ? Colors.white : const Color(0xFF1C1810))),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0, highlightElevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26), side: BorderSide(color: dark ? Colors.white10 : Colors.transparent))),
    dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xFF161618) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: bg,
        modalBackgroundColor: dark ? const Color(0xFF0B0B0D) : bg,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
    timePickerTheme: TimePickerThemeData(backgroundColor: dark ? const Color(0xFF161618) : Colors.white),
    datePickerTheme: DatePickerThemeData(backgroundColor: dark ? const Color(0xFF161618) : Colors.white, surfaceTintColor: Colors.transparent),
    segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(const StadiumBorder()))),
    snackBarTheme: SnackBarThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    dividerTheme: DividerThemeData(color: dark ? Colors.white10 : const Color(0x14000000), thickness: 1),
    // the way back: a round crystal button, the same on every page
    actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (c) => const CrystalBack()),
    popupMenuTheme: PopupMenuThemeData(
        color: dark ? const Color(0xF21C1C1F) : const Color(0xF5FFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 14,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white.withValues(alpha: dark ? 0.12 : 0.9))),
        textStyle: TextStyle(fontFamily: uiFont, fontSize: 15, fontWeight: FontWeight.w600, color: dark ? Colors.white : const Color(0xFF1C1810))),
    appBarTheme: AppBarTheme(
      // the way back sits where the mushaf button sits on the main pages, on every page
      leadingWidth: 70,
      backgroundColor: bg,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      foregroundColor: dark ? Colors.white : const Color(0xFF2A2318),
      titleTextStyle: TextStyle(
          fontFamily: uiFont, fontSize: 19, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF2A2318)),
    ),
  );
}

OverlayEntry? _toastEntry;
Timer? _toastTimer;

/// A short word after an action: a light capsule at the top of the screen with a green tick.
/// A message of failure («تعذّر…», «لا…», «ليس…») carries a quiet mark instead of the tick.
void toast(BuildContext c, String m) {
  final overlay = Overlay.maybeOf(c, rootOverlay: true);
  if (overlay == null) return;
  if (m.contains('الإنترنت') || m.contains('الاتصال') || m.contains('الشبكة')) {
    showNetNotice(c);
    return;
  }
  _toastTimer?.cancel();
  _toastEntry?.remove();
  final dark = Theme.of(c).brightness == Brightness.dark;
  final bad = m.startsWith('تعذّر') || m.startsWith('لا ') || m.startsWith('ليس') || m.startsWith('لم ') || m.contains('فشل');
  final entry = OverlayEntry(
    builder: (ctx) => Positioned(
      top: MediaQuery.of(ctx).padding.top + 8,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, -14 * (1 - v)), child: child)),
            child: Material(
              color: dark ? const Color(0xFF202022) : const Color(0xFFF3F1EC),
              elevation: 6,
              shadowColor: Colors.black38,
              shape: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(bad ? Sf.info_rounded : Sf.check_circle_rounded, color: bad ? kGoldDeep : const Color(0xFF2E8B63), size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(m,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: uiFont,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                            decoration: TextDecoration.none,
                            color: dark ? const Color(0xFFE9E3D2) : const Color(0xFF1C1810)))),
                ]),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _toastEntry = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 2200), () {
    if (_toastEntry == entry) {
      entry.remove();
      _toastEntry = null;
    }
  });
}

/// Rounded square with an icon, like grouped iOS settings: a filled tile with a white sign.
/// Each sign takes its own colour from one family, the same wherever it shows.
class IconSquare extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconSquare(this.icon, this.color, {super.key, this.size = 32});
  @override
  Widget build(BuildContext context) {
    final c = color == Colors.red ? const Color(0xFFFF3B30) : (RowTones.of(context)?[icon] ?? rowTint(icon));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Colors.white, 0.22)!.withValues(alpha: 0.90), c.withValues(alpha: 0.80)]),
        borderRadius: BorderRadius.circular(size * 0.27),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.8),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.58),
    );
  }
}

/// The colours of the marks on one page, chosen for it, so that no two beside each other are alike; a mark that is
/// not named keeps the colour it has everywhere ([rowTint]).
class RowTones extends InheritedWidget {
  final Map<IconData, Color> tones;
  const RowTones({super.key, required this.tones, required super.child});
  static Map<IconData, Color>? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<RowTones>()?.tones;
  @override
  bool updateShouldNotify(RowTones o) => !identical(o.tones, tones);
}

Color rowTint(IconData icon) {
  const tones = [0xFFFF9500, 0xFF34C759, 0xFF00C7BE, 0xFF30B0C7, 0xFF32ADE6, 0xFF007AFF, 0xFF5856D6, 0xFFAF52DE, 0xFFFF2D55, 0xFF8E8E93, 0xFFA2845E];
  final h = ((Sf.keyOf(icon) * 2654435761) & 0x7fffffff) >> 7;
  return Color(tones[h % tones.length]);
}

/// The frost behind a pane of glass. On a weak phone (see [Lite]) it is not drawn: the pane stands on a
/// plain face of the app's own colour instead, in the same shape. The tree keeps one shape either way,
/// so a pane that turns light while open loses nothing of what is in it.
class Frost extends StatefulWidget {
  final double sigma;
  final Widget child;

  /// Day or night of what the pane lies on, when that is not the app's own (the mushaf page).
  final bool? dark;

  /// A veil over the whole page rather than a pane: it gets no plain face, only loses its frost.
  final bool veil;

  /// How far a small window has come in, where the glass itself grows with it (see [GlassComing]): it is frosted
  /// all the way, more and more, and never changes its face.
  final double? come;
  const Frost({super.key, required this.sigma, required this.child, this.dark, this.veil = false, this.come});
  @override
  State<Frost> createState() => _FrostState();
}

class _FrostState extends State<Frost> {
  /// The coming and going of the window or sheet this pane belongs to, where it belongs to one.
  Animation<double>? _way;
  bool _moving = false, _page = false;

  static bool _runs(AnimationStatus s) => s == AnimationStatus.forward || s == AnimationStatus.reverse;

  void _onWay(AnimationStatus s) {
    final m = _runs(s);
    if (m != _moving && mounted) setState(() => _moving = m);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // a window or a sheet on its way in or out is redrawn many times a second, and frosting what lies
    // behind it each time is the heaviest drawing in the app: while it moves it wears a plain face, and
    // takes its frost the moment it rests. So does a pane at the top of a page while the page comes or goes:
    // nothing but the page's own ground lies under it then, so its plain face is that very ground, and the
    // change is not seen. The panes over the mushaf are given their ground by [GlassFade].
    final r = ModalRoute.of(context);
    _page = r is PageRoute;
    final a = r is PopupRoute || (r is PageRoute && !r.isFirst && widget.dark == null) ? r!.animation : null;
    if (identical(a, _way)) return;
    _way?.removeStatusListener(_onWay);
    _way = a;
    a?.addStatusListener(_onWay);
    _moving = a != null && _runs(a.status);
  }

  @override
  void dispose() {
    _way?.removeStatusListener(_onWay);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = context.dependOnInheritedWidgetOfExactType<_Fading>();
    final come = widget.come;
    final moving = come == null && (_moving || (fade?.moving ?? false));
    final ground = _page ? Theme.of(context).scaffoldBackgroundColor : null;
    return ValueListenableBuilder<bool>(
        valueListenable: Lite.on,
        child: widget.child,
        builder: (context, lite, child) {
          final night = widget.dark ?? isDark(context);
          final plain = lite
              ? (night ? const Color(0xFF242427) : const Color(0xFFF3F3F6)).withValues(alpha: come ?? 1)
              : (moving ? ((fade != null && fade.moving ? fade.under : null) ?? ground ?? behindGlass(context)) : const Color(0x00000000));
          return ColoredBox(
            color: widget.veil ? const Color(0x00000000) : plain,
            child: BackdropFilter(enabled: !lite && !moving, filter: ImageFilter.blur(sigmaX: widget.sigma * (come ?? 1), sigmaY: widget.sigma * (come ?? 1)), child: child),
          );
        },
      );
  }
}

/// The colour that frost would have over the page behind a window: the page's ground with a little of its writing in
/// it, under the shade the window lays on the page. A window on its way wears it, so that when the frost takes its
/// place nothing is seen to change (a white face turning grey at the end was a flash, 2026-12-30).
Color behindGlass(BuildContext context) {
  final night = isDark(context);
  final ground = Color.lerp(Theme.of(context).scaffoldBackgroundColor, night ? Colors.white : Colors.black, 0.07)!;
  return Color.alphaBlend(ModalRoute.of(context)?.barrierColor ?? const Color(0x00000000), ground);
}

/// A window or a sheet begins its way only when it has been drawn once. The first drawing of a long one takes longer
/// than a frame, and its way was counted from before it: the window was first seen with most of its way behind it,
/// which read as a jump (2026-12-30).
class FirstDrawn extends StatefulWidget {
  final Widget child;
  const FirstDrawn({super.key, required this.child});
  @override
  State<FirstDrawn> createState() => _FirstDrawnState();
}

class _FirstDrawnState extends State<FirstDrawn> {
  bool _seen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seen) return;
    _seen = true;
    final r = ModalRoute.of(context);
    // ignore: invalid_use_of_protected_member
    final c = r is TransitionRoute ? r?.controller : null;
    if (c == null || !c.isAnimating || c.status != AnimationStatus.forward || c.value > 0.001) return;
    c.stop();
    WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.scheduleFrameCallback((_) {
          if (mounted && !c.isAnimating && c.status == AnimationStatus.forward) c.forward();
        }));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A small window of glass on its way in or out. The glass under it is not made faint as one picture (glass made faint
/// frosts nothing: it had to wear a plain white face on the way, and turned grey at the end, which was a flash): it
/// is frosted from the first moment, more and more, and what is written on it comes a moment after.
class GlassComing extends InheritedWidget {
  final Animation<double>? a;
  const GlassComing({super.key, required this.a, required super.child});
  @override
  bool updateShouldNotify(GlassComing o) => !identical(o.a, a);
}

class _Fading extends InheritedWidget {
  final bool moving;
  final Color? under;
  const _Fading({required this.moving, required this.under, required super.child});
  @override
  bool updateShouldNotify(_Fading o) => o.moving != moving || o.under != under;
}

/// Panes of glass that come in over a page and leave it (the bars of the mushaf). Glass that is made faint
/// cannot frost what lies behind it: the letters of the page stood sharp through the bars all the way in, and
/// were gone at once at the end, which read as a jerk. While they come and go the panes wear [under], the
/// colour the frost itself has over this page, so the page is covered evenly and nothing jumps; and the phone
/// is spared the frosting of every moment on the way.
class GlassFade extends StatefulWidget {
  final bool show;

  /// How far off its place it comes from, in its own size.
  final Offset from;
  final Color? under;
  final Widget child;
  const GlassFade({super.key, required this.show, required this.child, this.from = Offset.zero, this.under});
  @override
  State<GlassFade> createState() => _GlassFadeState();
}

class _GlassFadeState extends State<GlassFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 280), reverseDuration: const Duration(milliseconds: 220), value: widget.show ? 1 : 0);
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInOut);
  late Animation<Offset> _p = Tween(begin: widget.from, end: Offset.zero).animate(_a);
  late bool _moving = !widget.show;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      final m = s != AnimationStatus.completed;
      if (m != _moving && mounted) setState(() => _moving = m);
    });
  }

  @override
  void didUpdateWidget(GlassFade old) {
    super.didUpdateWidget(old);
    if (old.from != widget.from) _p = Tween(begin: widget.from, end: Offset.zero).animate(_a);
    if (old.show != widget.show) widget.show ? _c.forward() : _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: !widget.show,
        child: SlideTransition(
          position: _p,
          child: RepaintBoundary(
            child: FadeTransition(opacity: _a, child: _Fading(moving: _moving, under: widget.under, child: widget.child)),
          ),
        ),
      );
}


/// Crystal: what is behind shows through, blurred, under a bright edge and a soft light from above.
/// The bottom bar, the round buttons over the pages and the floating sheets are all made of it.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double tint;
  final bool lifted;

  /// A short shadow, for a pane in a page's top line: the line cuts what falls under it, and a long shadow
  /// showed there as a pale square round the pane.
  final bool near;

  /// Over the mushaf page the glass follows the page's own day or night, not the app's.
  final bool? dark;
  const Glass({super.key, required this.child, this.radius = 28, this.tint = 1, this.lifted = true, this.near = false, this.dark});

  static final Animatable<double> _soon = CurveTween(curve: const Interval(0, 0.55, curve: Curves.easeOut));
  static final Animatable<double> _then = CurveTween(curve: const Interval(0.18, 0.85));

  @override
  Widget build(BuildContext context) {
    final way = context.dependOnInheritedWidgetOfExactType<GlassComing>()?.a;
    if (way == null) return _pane(context, null, child);
    // what is on the pane may have glass of its own: that one stands as it is
    final inner = GlassComing(a: null, child: FadeTransition(opacity: way.drive(_then), child: child));
    return AnimatedBuilder(animation: way, child: inner, builder: (context, c) => _pane(context, _soon.transform(way.value.clamp(0.0, 1.0)), c!));
  }

  Widget _pane(BuildContext context, double? come, Widget child) {
    final dark = this.dark ?? isDark(context), x = come ?? 1.0, tint = this.tint * x;
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: lifted
            ? [
                near
                    ? BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.28 : 0.07), blurRadius: 6, offset: const Offset(0, 1.5))
                    : BoxShadow(color: Colors.black.withValues(alpha: (dark ? 0.35 : 0.10) * x), blurRadius: 22, offset: const Offset(0, 8)),
                BoxShadow(color: Colors.black.withValues(alpha: (dark ? 0.2 : 0.04) * x), blurRadius: 3, offset: const Offset(0, 1)),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Frost(
          sigma: 26,
          dark: dark,
          come: come,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? [Colors.white.withValues(alpha: 0.12 * tint), Colors.white.withValues(alpha: 0.05 * tint)]
                    : [Colors.white.withValues(alpha: 0.50 * tint), Colors.white.withValues(alpha: 0.33 * tint)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: (dark ? 0.18 : 0.9) * x), width: 1.2),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.42, 1],
                  colors: [
                    Colors.white.withValues(alpha: (dark ? 0.07 : 0.22) * x),
                    Colors.white.withValues(alpha: 0),
                    Colors.black.withValues(alpha: (dark ? 0.06 : 0.015) * x),
                  ],
                ),
              ),
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// A question or a word to the reader in the middle of the screen, on the same frosted glass as the
/// app's sheets and lists: its title, what it says, and its answers as the app's own round buttons.
/// It takes what the old dialog took, so every such window in the app is this one.
class GlassDialog extends StatelessWidget {
  final Widget? icon, title, content;
  final List<Widget>? actions;
  const GlassDialog({super.key, this.icon, this.title, this.content, this.actions});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final th = Theme.of(context);
    final ink = dark ? Colors.white : const Color(0xFF1F1B14);
    final fill = dark ? const Color(0xFFF1EEE7) : const Color(0xFF2B241B);
    final onFill = dark ? const Color(0xFF1F1B14) : Colors.white;
    const r = BorderRadius.all(Radius.circular(30));
    const shape = StadiumBorder();
    const pad = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
    final route = ModalRoute.of(context);
    // the app's own font, as on every button
    final label = (th.textTheme.labelLarge ?? const TextStyle()).copyWith(fontSize: 15, fontWeight: FontWeight.w800);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.45 : 0.16), blurRadius: 34, offset: const Offset(0, 12))],
          ),
          child: ClipRRect(
            borderRadius: r,
            child: Frost(
              sigma: 30,
              dark: dark,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark ? const [Color(0xE62A2A2E), Color(0xEB1C1C1F)] : const [Color(0xEBFBFBFD), Color(0xF0F2F2F7)],
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.14 : 0.85), width: 1),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Theme(
                    data: th.copyWith(
                      filledButtonTheme: FilledButtonThemeData(
                          style: FilledButton.styleFrom(backgroundColor: fill, foregroundColor: onFill, shape: shape, padding: pad, textStyle: label, elevation: 0)),
                      textButtonTheme: TextButtonThemeData(
                          style: TextButton.styleFrom(
                              foregroundColor: ink, backgroundColor: ink.withValues(alpha: dark ? 0.10 : 0.06), shape: shape, padding: pad, textStyle: label)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
                      child: _InSight(route: route, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (icon != null) ...[
                          IconTheme.merge(data: IconThemeData(size: 30, color: ink), child: Center(child: icon!)),
                          const SizedBox(height: 10),
                        ],
                        if (title != null)
                          DefaultTextStyle.merge(
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, height: 1.5, color: ink),
                            child: title!,
                          ),
                        if (title != null && content != null) const SizedBox(height: 8),
                        if (content != null)
                          Flexible(
                            child: DefaultTextStyle.merge(
                              style: TextStyle(fontSize: 15, height: 1.7, color: ink.withValues(alpha: 0.82)),
                              child: content!,
                            ),
                          ),
                        if (actions != null && actions!.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          OverflowBar(alignment: MainAxisAlignment.end, overflowAlignment: OverflowBarAlignment.end, spacing: 8, overflowSpacing: 8, children: actions!),
                        ],
                      ])),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Takes a touch only while its window is the one in sight. Two quick presses on a slow phone come together: the
/// first closes the window, and the second then closed whatever stood under it, with an answer that was not its own.
class _InSight extends SingleChildRenderObjectWidget {
  final ModalRoute<Object?>? route;
  const _InSight({required this.route, super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderInSight(route);
  @override
  void updateRenderObject(BuildContext context, covariant _RenderInSight o) => o.route = route;
}

class _RenderInSight extends RenderProxyBox {
  ModalRoute<Object?>? route;
  _RenderInSight(this.route);
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => (route?.isCurrent ?? true) && super.hitTest(result, position: position);
}

/// A round crystal button, one size everywhere.
class GlassCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final String? tip;
  const GlassCircle(this.icon, {super.key, this.onTap, this.size = kTopH, this.color, this.tip});
  @override
  Widget build(BuildContext context) {
    final w = Glass(
      radius: size / 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Icon(icon, size: size * 0.46, color: color ?? (isDark(context) ? Colors.white : const Color(0xFF1F1B14)))),
      ),
    );
    final b = Pulse(low: 0.9, child: w);
    return tip == null ? b : Tooltip(message: tip!, child: b);
  }
}

/// A mark at the top of a page (search, settings…): the same floating glass circle as the way back.
class BarIcon extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final double? iconSize;
  final EdgeInsetsGeometry? padding;
  final VisualDensity? visualDensity;
  final BoxConstraints? constraints;
  final double? splashRadius;
  const BarIcon(
      {super.key, required this.icon, this.onPressed, this.tooltip, this.color, this.iconSize, this.padding, this.visualDensity, this.constraints, this.splashRadius});
  @override
  Widget build(BuildContext context) {
    final ink = color ?? (isDark(context) ? Colors.white : const Color(0xFF1F1B14));
    final w = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Center(
        widthFactor: 1,
        child: Pulse(
          low: 0.9,
          child: Opacity(
            opacity: onPressed == null ? 0.45 : 1,
            child: Glass(
              radius: kTopH / 2,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(width: kTopH, height: kTopH, child: IconTheme.merge(data: IconThemeData(size: kTopIcon, color: ink), child: Center(child: icon))),
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// The beat of a button under the finger: it sinks a little, then springs back.
class Pulse extends StatefulWidget {
  final Widget child;
  final double low;
  const Pulse({super.key, required this.child, this.low = 0.95});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> {
  bool _down = false;
  Offset? _at;
  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (e) {
          _at = e.position;
          _set(true);
        },
        onPointerUp: (e) {
          // the light tap of the phone under the finger, as its own buttons give; not while scrolling
          final d = _at;
          if (d != null && (e.position - d).distance < 12) HapticFeedback.selectionClick();
          _at = null;
          _set(false);
        },
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? widget.low : 1,
          duration: Duration(milliseconds: _down ? 90 : 460),
          curve: _down ? Curves.easeOut : Curves.elasticOut,
          child: widget.child,
        ),
      );
}

/// The round way-back button: white and a little see-through, like the phone's.
/// The height of every button at the top of every page, as on the iPhone: 44.
const double kTopH = 44;

/// The size of every mark in the buttons at the top of every page.
const double kTopIcon = 22;

class CrystalBack extends StatelessWidget {
  /// In place of the arrow back (a cross for a page that closes).
  final IconData? icon;
  const CrystalBack({super.key, this.icon});
  @override
  Widget build(BuildContext context) => TopMorph(side: 'lead', child: _crystal(context));

  Widget _crystal(BuildContext context) {
    final dark = isDark(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.28 : 0.07), blurRadius: 6, offset: const Offset(0, 1.5)),
          BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.18 : 0.04), blurRadius: 1.5, offset: const Offset(0, 0.5)),
        ],
      ),
      child: ClipOval(
        child: Frost(
          sigma: 14,
          dark: dark,
          child: Container(
            width: kTopH,
            height: kTopH,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? [Colors.white.withValues(alpha: 0.18), Colors.white.withValues(alpha: 0.09)]
                    : [Colors.white.withValues(alpha: 0.58), Colors.white.withValues(alpha: 0.40)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.18 : 0.95), width: 1),
            ),
            child: Icon(icon ?? (rtl ? Sf.chevron_right_rounded : Sf.chevron_left_rounded), size: icon == null ? 25 : 21, color: dark ? Colors.white : const Color(0xFF1F1B14)),
          ),
        ),
      ),
    );
  }
}

/// A strip of places with one lens that slides to the chosen one and follows the finger,
/// like the bar at the bottom. Used above pages that have several faces.
class LensTabs extends StatefulWidget {
  final List<(IconData?, String)> items;
  final int selected;
  final ValueChanged<int> onChanged;
  final Color? tone;
  final bool dark;
  const LensTabs({super.key, required this.items, required this.selected, required this.onChanged, this.tone, this.dark = false});
  @override
  State<LensTabs> createState() => _LensTabsState();
}

class _LensTabsState extends State<LensTabs> {
  int? _drag;
  @override
  Widget build(BuildContext context) {
    final dark = widget.dark || isDark(context);
    final tone = widget.tone ?? accentOf(dark);
    final idle = dark ? const Color(0xFFB9AE96) : const Color(0xFF6E6A62);
    final n = widget.items.length;
    final withIcons = widget.items.any((e) => e.$1 != null);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final at = _drag ?? widget.selected;
    return Container(
      height: withIcons ? 62 : 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.07) : const Color(0x12000000),
        borderRadius: BorderRadius.circular(withIcons ? 24 : 22),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / n;
        int idx(double dx) => ((rtl ? c.maxWidth - dx : dx) / w).floor().clamp(0, n - 1);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final i = idx(d.localPosition.dx);
            if (i != widget.selected) {
              HapticFeedback.selectionClick();
              widget.onChanged(i);
            }
          },
          onHorizontalDragStart: (d) => setState(() => _drag = idx(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) {
            final i = idx(d.localPosition.dx);
            if (i != _drag) {
              HapticFeedback.selectionClick();
              setState(() => _drag = i);
            }
          },
          onHorizontalDragCancel: () => setState(() => _drag = null),
          onHorizontalDragEnd: (_) {
            final i = _drag;
            setState(() => _drag = null);
            if (i != null && i != widget.selected) widget.onChanged(i);
          },
          child: Stack(clipBehavior: Clip.none, children: [
            AnimatedPositionedDirectional(
              duration: Duration(milliseconds: _drag == null ? 340 : 150),
              curve: _drag == null ? Curves.easeOutBack : Curves.easeOut,
              start: at * w - (_drag == null ? 0 : 3),
              top: _drag == null ? 0 : -3,
              bottom: _drag == null ? 0 : -3,
              width: w + (_drag == null ? 0 : 6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dark ? Colors.white.withValues(alpha: _drag == null ? 0.14 : 0.22) : Colors.white,
                  borderRadius: BorderRadius.circular(withIcons ? 21 : 19),
                  border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.14 : 1)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _drag == null ? 0.08 : 0.18), blurRadius: _drag == null ? 8 : 16, offset: const Offset(0, 3))],
                ),
              ),
            ),
            Row(children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (widget.items[i].$1 != null) ...[
                      Icon(widget.items[i].$1, size: 23, color: i == at ? tone : idle),
                      const SizedBox(height: 2),
                    ],
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(widget.items[i].$2,
                          maxLines: 1,
                          style: TextStyle(fontSize: 13, fontWeight: i == at ? FontWeight.w800 : FontWeight.w600, color: i == at ? tone : idle)),
                    ),
                  ]),
                ),
            ]),
          ]),
        );
      }),
    );
  }
}

/// A crystal menu that opens out of its button; a finger held down slides over the rows and the
/// row under it lights, and lifting the finger chooses it.
class GlassMenuButton<T> extends StatelessWidget {
  final List<(T, String, IconData?)> items;
  final ValueChanged<T> onSelected;
  final Widget? icon;
  const GlassMenuButton({super.key, required this.items, required this.onSelected, this.icon});
  @override
  Widget build(BuildContext context) => IconButton(
        icon: icon ?? const Icon(Sf.more_horiz_rounded),
        onPressed: () async {
          final box = context.findRenderObject() as RenderBox;
          final at = box.localToGlobal(box.size.center(Offset.zero));
          final v = await showGlassMenu<T>(context, at, items);
          if (v != null) onSelected(v);
        },
      );
}

Future<T?> showGlassMenu<T>(BuildContext context, Offset at, List<(T, String, IconData?)> items) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<T>(
    context: context,
    // its glass comes in by itself (GlassComing): the window's own fading would take the frost away on the way
    transitionBuilder: (_, __, ___, child) => child,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.black.withValues(alpha: 0.06),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, a, _) => FirstDrawn(child: _GlassMenu<T>(at: at, items: items, anim: a)),
  );
}

/// A crystal panel that grows out of a corner of the screen, like the menus of the phone:
/// what is behind shows through it, and a touch outside closes it.
Future<T?> showGlassPanel<T>(BuildContext context, {required WidgetBuilder builder, bool left = true, double top = 0}) {
  HapticFeedback.selectionClick();
  final dir = Directionality.of(context);
  return showGeneralDialog<T>(
    context: context,
    // its glass comes in by itself (GlassComing): the window's own fading would take the frost away on the way
    transitionBuilder: (_, __, ___, child) => child,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.black.withValues(alpha: 0.10),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, a, _) {
      final mq = MediaQuery.of(ctx);
      final w = math.min(344.0, mq.size.width - 24);
      final t = top > 0 ? top : mq.padding.top + 62;
      return FirstDrawn(child: Stack(children: [
        Positioned(
          left: left ? 12 : null,
          right: left ? null : 12,
          top: t,
          width: w,
          child: GlassComing(a: a, child: AnimatedBuilder(
            animation: a,
            builder: (_, child) {
              final v = Curves.easeOutBack.transform(a.value.clamp(0.0, 1.0));
              return Transform.scale(scale: 0.25 + 0.75 * v, alignment: left ? Alignment.topLeft : Alignment.topRight, child: child);
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: math.max(200.0, mq.size.height - t - mq.padding.bottom - 24)),
              child: Glass(
                radius: 30,
                tint: 1.12,
                // its own ground for the touch of a row to show on (under the glass's face it was hidden)
                child: Directionality(textDirection: dir, child: Material(type: MaterialType.transparency, child: MoreBelow(child: Builder(builder: builder)))),
              ),
            ),
          )),
        ),
      ]));
    },
  );
}

class _GlassMenu<T> extends StatefulWidget {
  final Offset at;
  final List<(T, String, IconData?)> items;
  final Animation<double> anim;
  const _GlassMenu({required this.at, required this.items, required this.anim});
  @override
  State<_GlassMenu<T>> createState() => _GlassMenuState<T>();
}

class _GlassMenuState<T> extends State<_GlassMenu<T>> {
  static const _rowH = 50.0;
  int? _hot;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final dark = isDark(context);
    const w = 250.0;
    final h = widget.items.length * _rowH + 12;
    final left = (widget.at.dx - w / 2).clamp(12.0, mq.size.width - w - 12);
    final down = widget.at.dy + 18 + h < mq.size.height - mq.padding.bottom - 12;
    final top = down ? widget.at.dy + 18 : widget.at.dy - 18 - h;
    final ax = ((widget.at.dx - left) / w) * 2 - 1;
    int? rowAt(Offset p) {
      final i = ((p.dy - 6) / _rowH).floor();
      return (i < 0 || i >= widget.items.length || p.dx < 0 || p.dx > w) ? null : i;
    }

    void pick(int? i) {
      if (i == null) return;
      HapticFeedback.selectionClick();
      Navigator.of(context).pop(widget.items[i].$1);
    }

    return Stack(children: [
      Positioned(
        left: left,
        top: top,
        width: w,
        height: h,
        child: GlassComing(a: widget.anim, child: AnimatedBuilder(
          animation: widget.anim,
          builder: (_, child) {
            final v = Curves.easeOutBack.transform(widget.anim.value.clamp(0.0, 1.0));
            return Transform.scale(scale: 0.3 + 0.7 * v, alignment: Alignment(ax.clamp(-1.0, 1.0), down ? -1 : 1), child: child);
          },
          child: Glass(
            radius: 26,
            tint: 1.1,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanDown: (d) => setState(() => _hot = rowAt(d.localPosition)),
              onPanUpdate: (d) {
                final i = rowAt(d.localPosition);
                if (i != _hot) {
                  if (i != null) HapticFeedback.selectionClick();
                  setState(() => _hot = i);
                }
              },
              onPanCancel: () => setState(() => _hot = null),
              onPanEnd: (_) => pick(_hot),
              onTapUp: (d) => pick(rowAt(d.localPosition)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  for (var i = 0; i < widget.items.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 110),
                      height: _rowH,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: _hot == i ? (dark ? Colors.white.withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.07)) : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(children: [
                        if (widget.items[i].$3 != null) ...[
                          Icon(widget.items[i].$3, size: 21, color: dark ? Colors.white : const Color(0xFF1F1B14)),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(widget.items[i].$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontFamily: uiFont,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                  color: dark ? Colors.white : const Color(0xFF1F1B14))),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
        )),
      ),
    ]);
  }
}

/// A choice among many (a surah, a juz, the number of an ayah): the chosen one with a small arrow,
/// and a press opens a small crystal list out of it that stands at the chosen row and runs freely up
/// and down under the finger.
class GlassPick<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final TextStyle? style;

  /// Takes the whole width it is given (a field of its own) instead of the width of its words.
  final bool wide;

  /// The colour of its words and arrow where the page's own does not suit (white on a dark pane).
  final Color? ink;
  const GlassPick({super.key, required this.value, required this.items, required this.onChanged, this.style, this.wide = false, this.ink});

  @override
  Widget build(BuildContext context) {
    final on = ink ?? Theme.of(context).colorScheme.onSurface;
    var label = '';
    for (final e in items) {
      if (e.$1 == value) {
        label = e.$2;
        break;
      }
    }
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: on));
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final box = context.findRenderObject() as RenderBox;
        final v = await showGlassPick<T>(context, box.localToGlobal(Offset.zero) & box.size, items, value);
        if (v != null && v != value) onChanged(v);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, children: [
          if (wide) Expanded(child: text) else Flexible(child: text),
          const SizedBox(width: 6),
          Icon(Sf.keyboard_arrow_down_rounded, size: 17, color: on.withValues(alpha: 0.5)),
        ]),
      ),
    );
  }
}

/// The small crystal list of [GlassPick], opened out of the place [from] on the screen.
Future<T?> showGlassPick<T>(BuildContext context, Rect from, List<(T, String)> items, T value) {
  HapticFeedback.selectionClick();
  final dir = Directionality.of(context);
  return showGeneralDialog<T>(
    context: context,
    // its glass comes in by itself (GlassComing): the window's own fading would take the frost away on the way
    transitionBuilder: (_, __, ___, child) => child,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.black.withValues(alpha: 0.08),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, a, _) => FirstDrawn(child: Directionality(textDirection: dir, child: _GlassPickList<T>(from: from, items: items, value: value, anim: a))),
  );
}

class _GlassPickList<T> extends StatefulWidget {
  final Rect from;
  final List<(T, String)> items;
  final T value;
  final Animation<double> anim;
  const _GlassPickList({required this.from, required this.items, required this.value, required this.anim});
  @override
  State<_GlassPickList<T>> createState() => _GlassPickListState<T>();
}

class _GlassPickListState<T> extends State<_GlassPickList<T>> {
  static const _rowH = 46.0;
  ScrollController? _sc;
  double _h = 0, _w = 0;
  late final int _at = math.max(0, widget.items.indexWhere((e) => e.$1 == widget.value));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sc != null) return;
    final mq = MediaQuery.of(context);
    // six rows and a half: the half row says there is more, and the list stays small
    final all = widget.items.length * _rowH + 12;
    _h = math.min(all, math.max(_rowH * 3, math.min(_rowH * 6.5 + 6, mq.size.height - mq.padding.vertical - 40)));
    // as wide as its longest row asks, never a wide sheet
    var longest = '';
    for (final e in widget.items) {
      if (e.$2.length > longest.length) longest = e.$2;
    }
    final tp = TextPainter(
        text: TextSpan(text: longest, style: TextStyle(fontFamily: uiFont, fontSize: 15.5, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.rtl,
        maxLines: 1)
      ..layout();
    final most = math.max(120.0, math.min(300.0, mq.size.width - 24));
    _w = (tp.width + 78).clamp(math.min(132.0, most), most).toDouble();
    tp.dispose();
    // it opens standing at the chosen row, in the middle when it can be
    _sc = ScrollController(initialScrollOffset: (_at * _rowH + 6 - (_h - _rowH) / 2).clamp(0.0, math.max(0.0, all - _h)).toDouble());
  }

  @override
  void dispose() {
    _sc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1F1B14);
    final tone = accentOf(dark);
    final from = widget.from;
    // beside the edge of its button that is nearer the side of the screen, under it when there is room
    final left = (from.center.dx < mq.size.width / 2 ? from.left : from.right - _w).clamp(12.0, math.max(12.0, mq.size.width - _w - 12)).toDouble();
    final floor = mq.size.height - mq.padding.bottom - 12;
    final down = from.bottom + 6 + _h <= floor;
    final top = (down ? from.bottom + 6 : from.top - 6 - _h).clamp(mq.padding.top + 8, math.max(mq.padding.top + 8, floor - _h)).toDouble();
    final ax = (((from.center.dx - left) / _w) * 2 - 1).clamp(-1.0, 1.0).toDouble();
    return Stack(children: [
      Positioned(
        left: left,
        top: top,
        width: _w,
        height: _h,
        child: GlassComing(a: widget.anim, child: AnimatedBuilder(
          animation: widget.anim,
          builder: (_, child) {
            final v = Curves.easeOutBack.transform(widget.anim.value.clamp(0.0, 1.0));
            return Transform.scale(scale: 0.3 + 0.7 * v, alignment: Alignment(ax, down ? -1 : 1), child: child);
          },
          child: Glass(
            radius: 24,
            tint: 1.14,
            // the rows melt into the glass at its two ends instead of being cut
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 10 / r.height, 1 - 10 / r.height, 1],
                colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              ).createShader(r),
              child: ListView.builder(
                controller: _sc,
                padding: const EdgeInsets.symmetric(vertical: 6),
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                itemExtent: _rowH,
                itemCount: widget.items.length,
                itemBuilder: (_, i) {
                  final on = i == _at;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop(widget.items[i].$1);
                      },
                      child: Container(
                        decoration: on ? BoxDecoration(color: tone.withValues(alpha: dark ? 0.24 : 0.13), borderRadius: BorderRadius.circular(15)) : null,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        child: Row(children: [
                          Expanded(
                            child: Text(widget.items[i].$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontFamily: uiFont,
                                    fontSize: 15.5,
                                    fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                                    decoration: TextDecoration.none,
                                    color: on ? tone : ink)),
                          ),
                          if (on) Icon(Sf.check_rounded, size: 17, color: tone),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        )),
      ),
    ]);
  }
}

class GroupCard extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const GroupCard({super.key, this.title, required this.children});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(Padding(
          padding: EdgeInsetsDirectional.only(start: children[i] is GroupTile ? 62 : 16, end: 16),
          child: Container(height: 0.6, color: dark ? Colors.white12 : const Color(0x1F3C3C43)),
        ));
      }
      items.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
              child: Text(tr(title!), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: accentOf(dark))),
            ),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(26),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items)),
          ),
        ],
      ),
    );
  }
}

class GroupTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const GroupTile(
      {super.key,
      required this.icon,
      required this.color,
      required this.title,
      this.subtitle,
      this.trailing,
      this.onTap,
      this.onLongPress});
  @override
  Widget build(BuildContext context) {
    final muted = isDark(context) ? const Color(0xFFB9AE96) : const Color(0xFF8C8577);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(children: [
          IconSquare(icon, color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16.5)),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: TextStyle(fontSize: 13, height: 1.4, color: muted)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          trailing ?? (onTap != null ? FwdIcon(color: muted.withValues(alpha: 0.8), size: 22) : const SizedBox.shrink()),
        ]),
      ),
    );
  }
}

/// A choice among a few, in one crystal strip with a lens that slides to the chosen one,
/// the same as the bar at the bottom.
class Seg<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  const Seg({super.key, required this.values, required this.selected, required this.label, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final i = values.indexOf(selected);
    return LensTabs(
      items: [for (final v in values) (null, tr(label(v)))],
      selected: i < 0 ? 0 : i,
      onChanged: (n) => onChanged(values[n]),
    );
  }
}

/// A row of selectable pills.
class Pills<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  /// The one we advise, if any: written in green, with «موصى به» beside its name.
  final T? advised;
  const Pills({super.key, required this.values, required this.selected, required this.label, required this.onChanged, this.advised});
  static Color green(BuildContext context) => isDark(context) ? const Color(0xFF5CCB78) : const Color(0xFF1E8A3E);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          Pulse(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(v);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                // the chosen one is the raised white pane with the app's colour, as in the switches
                // over the mushaf; the others lie flat and see-through
                decoration: BoxDecoration(
                  color: v == selected
                      ? (isDark(context) ? Colors.white.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.92))
                      : advised != null && v == advised
                          ? green(context).withValues(alpha: 0.12)
                          : (isDark(context) ? Colors.white.withValues(alpha: 0.08) : const Color(0x14787880)),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                      color: advised != null && v == advised
                          ? green(context).withValues(alpha: 0.55)
                          : (v == selected ? accentOf(isDark(context)).withValues(alpha: 0.35) : Colors.transparent)),
                  boxShadow: v == selected && !isDark(context) ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 2))] : null,
                ),
                child: Text(advised != null && v == advised ? '${tr(label(v))} • ${tr('موصى به')}' : label(v),
                    style: TextStyle(
                        fontSize: 14,
                        color: advised != null && v == advised ? green(context) : (v == selected ? accentOf(isDark(context)) : cs.onSurface),
                        fontWeight: v == selected ? FontWeight.w700 : FontWeight.w500)),
              ),
            ),
          ),
      ],
    );
  }
}

class SurahNumberBadge extends StatelessWidget {
  final int n;
  const SurahNumberBadge(this.n, {super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      // the same soft round number on every list of the app, in the app's colour
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accentOf(isDark(context)).withValues(alpha: 0.30), width: 1.2),
        color: accentOf(isDark(context)).withValues(alpha: 0.08),
      ),
      child: Text(ar(n), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: accentOf(isDark(context)))),
    );
  }
}

const Map<String, String> kQuranFonts = {
  'AmiriQuran': 'أميري قرآن',
  'UthmanicHafs': 'العثماني (مجمع الملك فهد)',
  'Scheherazade': 'شهرزاد',
  'NotoNaskh': 'النسخ',
  'Lateef': 'لطيف',
};

class AppFonts {
  static List<String> available = ['AmiriQuran'];
  static bool surahNames = false;
  static Future<void> init() async {
    try {
      final l = List<String>.from(jsonDecode(await rootBundle.loadString('assets/data/fonts.json')) as List);
      available = [for (final f in kQuranFonts.keys) if (f == 'AmiriQuran' || l.contains(f)) f];
      surahNames = l.contains('SurahNames');
    } catch (_) {}
  }
}

/// One fixed mushaf font: the King Fahd Complex Uthmani script (Amiri Quran if missing).
String quranFont() => AppFonts.available.contains('UthmanicHafs') ? 'UthmanicHafs' : 'AmiriQuran';

/// Placeholder for features that will be switched on later.
Future<void> showSoon(BuildContext context, {String? title}) {
  return showDialog(
    context: context,
    builder: (ctx) => GlassDialog(
      icon: const Icon(Sf.lightbulb_rounded, color: kGold, size: 40),
      title: Text(title ?? tr('الذكاء الاصطناعي')),
      content: Text(tr('هذه الميزة قريبًا بإذن الله.'), textAlign: TextAlign.center),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('حسنًا')))],
    ),
  );
}

/// End-of-ayah mark: the mushaf font draws the number inside its ornament.
String ayahMark(int a) => (MushafLayout.I.ready && quranFont() == 'UthmanicHafs') ? ar(a) : '﴿${ar(a)}﴾';

/// The quarter that begins on [page], written short as in the printed mushaf («1/4 الحزب 24»);
/// null on a page where no quarter begins.
String? quarterStartLabel(int page) {
  final q = QuranData.I;
  if (page < 1 || page >= q.pageAyahs.length) return null;
  final here = q.pageAyahs[page];
  if (here.isEmpty) return null;
  int before = 0;
  if (page > 1 && q.pageAyahs[page - 1].isNotEmpty) before = q.ayahs[q.pageAyahs[page - 1].last].hq;
  int? started;
  for (final g in here) {
    final hq = q.ayahs[g].hq;
    if (hq != before) {
      started = hq;
      before = hq;
    }
  }
  if (started == null) return null;
  final h = ((started - 1) ~/ 4) + 1;
  const parts = ['', '1/4 ', '1/2 ', '3/4 '];
  return '${parts[(started - 1) % 4]}الحزب $h';
}

String hizbLabel(int hq) {
  final h = ((hq - 1) ~/ 4) + 1;
  switch ((hq - 1) % 4) {
    case 1:
      return 'ربع الحزب $h';
    case 2:
      return 'نصف الحزب $h';
    case 3:
      return 'ثلاثة أرباع الحزب $h';
    default:
      return 'الحزب $h';
  }
}


/// The main sections of the app, by their place in the root stack.
/// «المقرأة» shows everywhere while it is tried on TestFlight; a visitor sees the circles and «قريبًا» at the subscription.
/// Before a version goes to App Review this is decided again.
/// A build made for the stores carries no «المقرأة» at all; it is only in the builds he tries himself.
/// --dart-define=STORE=1 (or =true) makes the store build.
const bool kStoreBuild = String.fromEnvironment('STORE') == '1' || bool.fromEnvironment('STORE');
/// «المقرأة» shows in every build now (the store's too); its subscribing stays closed until opened.
bool get kMajlisOn => majlisVisible.value;

/// Buttons and notes of what is not built yet («قريبًا») stay out of the iPhone version as well.
bool get kUnfinishedOn => defaultTargetPlatform != TargetPlatform.iOS;

const int kTabBrowse = 0, kTabListen = 1, kTabMajlis = 2, kTabLibrary = 3, kTabSettings = 4, kTabMushaf = 5, kTabDurar = 6, kTabUmrah = 7, kTabHifz = 8;

/// The name of the section of memorizing in the bar and at the head of its page: one word, changed here alone.
const String kHifzName = 'سمّع';

/// The developer's two switches for the bar, obeyed by every phone: whether «المقرأة» stands in it (it lives inside
/// «حفظي» otherwise), and whether «الجوائز» does (he takes it out once the prizes are over). Either, both or neither.
final ValueNotifier<(bool, bool)> barExtra = ValueNotifier<(bool, bool)>((false, true));
bool get kMajlisInBar => kMajlisOn && barExtra.value.$1;

/// «الجوائز» in the bar, in the place «درر» once had: not a section of its own, a press opens the page of
/// the Umrah contest above the sections. Shown while the developer's card is the contest and is on.
bool get kUmrahOn => PromoStore.I.on && PromoStore.I.umrah;
VoidCallback? onUmrahTab;

/// The Kaaba as the app draws it, one mark in every place that needs it (the bar whole and small, the
/// qibla): seen from the front in one even line, with its belt, the band's small panels, and its door.
class KaabaGlyph extends StatelessWidget {
  final double size;
  final Color color;
  const KaabaGlyph({super.key, this.size = 28, required this.color});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _KaabaGlyph(color)));
}

/// «الجوائز» in the bar, whole and shrunk: the Kaaba as he drew it himself, in fine lines, taking the one
/// colour of the bar's other marks. He chose it for the bar; the qibla keeps the drawn mark above.
class KaabaLine extends StatelessWidget {
  final double size;
  final Color color;
  const KaabaLine({super.key, this.size = 28, required this.color});
  @override
  Widget build(BuildContext context) => Image.asset('assets/images/kaaba_line.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      // the drawn mark, should the picture not be found
      errorBuilder: (_, __, ___) => KaabaGlyph(size: size, color: color));
}

void paintKaaba(Canvas c, Rect box, Color color) {
  final s = box.width;
  Rect r(double a, double b, double d, double e) => Rect.fromLTRB(box.left + s * a, box.top + s * b, box.left + s * d, box.top + s * e);
  final cutOut = Paint()..blendMode = BlendMode.clear;
  c.saveLayer(box.inflate(1), Paint());
  final face = Paint()..color = color;
  // the House, full, and the low stone it stands on
  c.drawRRect(RRect.fromRectAndRadius(r(0.15, 0.10, 0.85, 0.83), Radius.circular(s * 0.06)), face);
  c.drawRRect(RRect.fromRectAndRadius(r(0.08, 0.86, 0.92, 0.93), Radius.circular(s * 0.035)), face);
  // the belt, one band with its writing running through it
  c.drawRect(r(0.15, 0.27, 0.85, 0.31), cutOut);
  c.drawRect(r(0.15, 0.41, 0.85, 0.45), cutOut);
  // the door, raised from the ground and toward one side
  c.drawRRect(RRect.fromRectAndRadius(r(0.56, 0.54, 0.71, 0.77), Radius.circular(s * 0.02)), cutOut);
  c.restore();
}

class _KaabaGlyph extends CustomPainter {
  final Color color;
  _KaabaGlyph(this.color);
  @override
  void paint(Canvas c, Size z) => paintKaaba(c, Offset.zero & z, color);

  @override
  bool shouldRepaint(_KaabaGlyph o) => o.color != color;
}

/// «درر» sits beside «المقرأة» and, like it, is only in the builds he tries himself.
bool get kDurarOn => true;

/// «درر» has no place of its own in the bar: it is entered from «المكتبة», whose books its quotes come
/// from, and while it is open the bar marks «المكتبة».
bool get kDurarInBar => false;

/// The mark of «درر»: a paper plane, a word sent on to others; full like the other marks of the bar.
class DurarIcon extends StatelessWidget {
  final double size;
  final Color color;
  const DurarIcon({super.key, this.size = 24, required this.color});
  @override
  Widget build(BuildContext context) => Icon(Icons.send_rounded, size: size, color: color);
}

/// How many pages now fill the whole screen whatever its width (the watch page turned on its side, as in
/// YouTube). While there is one, the app is not kept to a phone's width in the middle of a wide screen.
final ValueNotifier<int> wholeScreen = ValueNotifier<int>(0);

/// How long the bars over a page of the mushaf rest in sight before they leave it to itself; the
/// recitation page keeps the very same time.
const Duration kBarsRest = Duration(seconds: 5);

/// The widest a page of lists and cards is drawn. On a phone nothing changes; on a tablet such a page
/// keeps this comfortable width in the middle of the whole screen.
const double kWideMax = 900;

/// A page that takes the whole of a wide screen: the mushaf and the pages that show it.
abstract interface class WholePage {}

/// A page whose leaves turn under the finger to the right and the left: a finger drawn from the edge turns a leaf
/// there, and does not take the page away.
abstract interface class TurnsPages {}

/// Keeps a page of lists and cards to a comfortable width in the middle of a wide screen (a tablet),
/// on the app's own ground. On a phone, and while a page has asked for the whole screen, it is not there.
class Wide extends StatelessWidget {
  final Widget child;
  const Wide({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: wholeScreen,
        child: child,
        builder: (context, whole, child) {
          final mq = MediaQuery.of(context);
          if (whole > 0 || mq.size.width <= kWideMax) return child!;
          return ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Center(
              child: SizedBox(
                width: kWideMax,
                child: MediaQuery(data: mq.copyWith(size: Size(kWideMax, mq.size.height)), child: ClipRect(child: child)),
              ),
            ),
          );
        },
      );
}

/// A request to show one of the main sections, made from a page that sits above them.
final ValueNotifier<int?> navRequest = ValueNotifier<int?>(null);

/// A press on the mark of the section that is open takes its page back to its head. What scrolls up and down in
/// [c] is found by itself, whatever the page is made of; a page already at its head is left as it is.
void pageToTop(BuildContext? c) {
  if (c == null || !c.mounted) return;
  void walk(Element e) {
    final w = e.widget;
    if (w is Offstage && w.offstage || w is TickerMode && !w.enabled) return;
    if (e is StatefulElement && e.state is ScrollableState) {
      final s = e.state as ScrollableState;
      if (axisDirectionToAxis(s.axisDirection) == Axis.vertical) {
        final p = s.position;
        if (!p.hasContentDimensions || !p.hasPixels || p.pixels <= p.minScrollExtent + 1) return;
        // from far down it does not pass through everything on the way
        final far = p.viewportDimension * 2.5;
        if (p.pixels - p.minScrollExtent > far * 1.4) p.jumpTo(p.minScrollExtent + far);
        p.animateTo(p.minScrollExtent, duration: const Duration(milliseconds: 460), curve: Curves.easeOutCubic);
        return;
      }
    }
    e.visitChildren(walk);
  }

  HapticFeedback.selectionClick();
  walk(c as Element);
}

/// A press on the bar: the place the lens flew from, the place it flies to, and when. The bar is three bars
/// in truth (the sections', the mushaf's own, and the one over opened pages), and a press on one often
/// brings another in its place: that one goes on with the same flight from where it had come, so to the eye
/// it is one bar and one motion wherever it is pressed (asked 2026-12-28).
final ValueNotifier<(int, int, int)?> navFlight = ValueNotifier<(int, int, int)?>(null);

/// For the time of that flight the sections' bar stands over the mushaf's own, which waits unseen under it.
final ValueNotifier<bool> rootBarHold = ValueNotifier<bool>(false);

/// The main section on screen now.
final ValueNotifier<int> rootTab = ValueNotifier<int>(kTabBrowse);

/// A request to show a page of the mushaf (and light an ayah) in the mushaf's own place on the bar.
final ValueNotifier<(int, int?)?> mushafRequest = ValueNotifier<(int, int?)?>(null);

/// The page of «سمّع» on screen: 0 تسميع (the day's share is part of it), 1 اختبار, 2 أخطائي.
final ValueNotifier<int> hifzTab = ValueNotifier<int>(0);

/// The places of the bar of «سمّع», each with its mark and its own colour: its three pages (asked 2027-01-01: «اليوم»
/// is one with «تسميع», which is the first seen), and last, at the far side, «المقرأة», which is a way to it and no
/// page of the section.
const List<(IconData, String, Color)> kHifzTabs = [
  (Sf.mic_rounded, 'تسميع', Color(0xFFFF2D55)),
  (Sf.fact_check_rounded, 'اختبار', Color(0xFF2E9E5B)),
  (Sf.cancel_rounded, 'أخطائي', Color(0xFFFF9500)),
  (Sf.groups_rounded, 'المقرأة', Color(0xFF8A5E24)),
];

/// The place of «المقرأة» in that bar, and how many of the section's pages stand before it.
const int kHifzMajlis = 3, kHifzPages = 3;

/// «المقرأة» is open over «سمّع» (its page, or a page opened from it): the section's bar marks its place, and a press
/// on that place does not close it and open it again (seen 2027-01-01 in a film: every press made the page under
/// it show through, and the mark stayed on the page he came from).
final ValueNotifier<bool> majlisOpen = ValueNotifier<bool>(false);

/// The route of that open page, to come back to it from a page opened over it.
Route<dynamic>? majlisRoute;

/// A press on the place of «المقرأة» in the bar of «سمّع». Already open: it stays as it is, and a page opened over it
/// gives way to it. Else it comes in over whatever page is open, which goes when it is whole, so nothing under the
/// two shows through on the way; its way back is to the section.
void toMajlisPage(NavigatorState nav, Route<void> Function() make) {
  final open = majlisRoute;
  if (open != null && open.isActive) {
    nav.popUntil((r) => identical(r, open) || r.isFirst);
    return;
  }
  nav.pushAndRemoveUntil(make(), (r) => r.isFirst);
}

/// How many places the bar of «سمّع» has now: «المقرأة» stands in it while it is not in the app's own bar.
int get hifzPlaces => hifzShown.length;

/// The pages of «سمّع» in the order the developer gave its bar, without those he hid («تسميع» is never hidden).
/// It is kept in config/majlis («samme») and read with the rest of that record when the app opens (asked 2027-01-02:
/// «استطيع ترتيب الأيقونات الأربع وأحذف ما أردتُ من عند المطوّر»). A hidden page is only out of the bar: nothing
/// of it is removed.
final ValueNotifier<List<int>> hifzOrder = ValueNotifier<List<int>>(const [0, 1, 2, 3]);

/// The places of the bar now: that order, without «المقرأة» while it is in the app's own bar or not shown at all.
List<int> get hifzShown {
  final l = [
    for (final i in hifzOrder.value)
      if (i >= 0 && i < kHifzTabs.length && (i != kHifzMajlis || (kMajlisOn && !kMajlisInBar))) i
  ];
  return l.isEmpty ? const [0] : l;
}

/// The order as it is written («0,1,3»), and read: only known pages, each once, and «تسميع» put back first where it
/// is missing.
String hifzOrderText(List<int> l) => l.join(',');
List<int> hifzOrderOf(String? t) {
  if (t == null || t.trim().isEmpty) return const [0, 1, 2, 3];
  final l = <int>[];
  for (final x in t.split(',')) {
    final i = int.tryParse(x.trim());
    if (i != null && i >= 0 && i < kHifzTabs.length && !l.contains(i)) l.add(i);
  }
  if (!l.contains(0)) l.insert(0, 0);
  return l;
}

/// The main bar of the app: a see-through floating pill. Every place has the same size and the same colour;
/// only the open one is tinted. When [collapsed] it folds into one circle with the open section's icon,
/// and a search circle at the other end.
class NavPill extends StatefulWidget {
  final int selected;
  final ValueChanged<int> onTap;
  final VoidCallback onSearch;
  final VoidCallback? onMic;

  /// The round search button beside the full bar (the mushaf has no other search).
  final bool showSearch;
  final bool collapsed;

  /// Folded to a single circle carrying the app's own mark, nothing else (over a page with tools of its own).
  final bool solo;
  final VoidCallback? onExpand;

  /// In «سمّع», while the bar is folded: the section's own bar stands between the two circles, and a press on one
  /// of its four places is told here.
  final ValueChanged<int>? onSub;
  const NavPill(
      {super.key,
      required this.selected,
      required this.onTap,
      required this.onSearch,
      this.onMic,
      this.showSearch = false,
      this.collapsed = false,
      this.solo = false,
      this.onExpand,
      this.onSub});

  static IconData iconOf(int tab) => _NavPillState.iconOf(tab);

  @override
  State<NavPill> createState() => _NavPillState();
}

class _NavPillState extends State<NavPill> {
  int get selected => widget.selected == kTabDurar && !kDurarInBar ? kTabLibrary : widget.selected;
  ValueChanged<int> get onTap => (t) => t == kTabUmrah ? onUmrahTab?.call() : widget.onTap(t);

  void _re() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    PromoStore.I.addListener(_re);
    barExtra.addListener(_re);
    navFlight.addListener(_onFlight);
    _join(first: true);
  }

  @override
  void dispose() {
    PromoStore.I.removeListener(_re);
    barExtra.removeListener(_re);
    navFlight.removeListener(_onFlight);
    super.dispose();
  }

  /// This bar itself was pressed: its own lens is already on its way.
  bool _mine = false;

  /// A flight joined from another bar: the place (counted in places, from the bar's start) the lens stands at
  /// for one frame before it goes on, and how awake the drop was then (a bar new to the screen).
  double? _fromAt, _wake;

  void _tell(int to) {
    _mine = true;
    navFlight.value = (selected, to, DateTime.now().millisecondsSinceEpoch);
    _mine = false;
  }

  void _onFlight() {
    if (!_mine && mounted) _join();
  }

  List<(int, IconData, String)> get _shown =>
      [for (final it in _items) if ((it.$1 != kTabMajlis || kMajlisInBar) && (it.$1 != kTabDurar || (kDurarOn && kDurarInBar)) && (it.$1 != kTabUmrah || (kUmrahOn && barExtra.value.$2))) it];

  /// Goes on with the flight another bar began, from where it had come by now.
  void _join({bool first = false}) {
    final f = navFlight.value;
    if (f == null || _touch || collapsed) return;
    final age = DateTime.now().millisecondsSinceEpoch - f.$3;
    if (age < 0 || age > 320) return;
    final shown = _shown;
    final a = shown.indexWhere((e) => e.$1 == f.$1), b = shown.indexWhere((e) => e.$1 == f.$2);
    if (b < 0) return;
    void set() {
      _drag = b;
      _fromAt = a < 0 ? b.toDouble() : a + (b - a) * Curves.easeOutCubic.transform((age / 300).clamp(0.0, 1.0));
      if (first) _wake = Curves.easeOut.transform((age / 240).clamp(0.0, 1.0));
    }

    if (first) {
      set();
    } else {
      setState(set);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _fromAt == null) return;
      setState(() {
        _fromAt = null;
        if (_drag == b && !_touch) _dx = (b + 0.5) * _w;
      });
    });
    Future.delayed(const Duration(milliseconds: 380), () {
      if (mounted && !_touch && _drag == b) setState(() => _drag = null);
    });
  }
  VoidCallback get onSearch => widget.onSearch;
  VoidCallback? get onMic => widget.onMic;
  bool get showSearch => widget.showSearch;
  bool get collapsed => widget.collapsed;
  VoidCallback? get onExpand => widget.onExpand;

  /// While a finger slides along the bar: the place under it (the lens follows), else null.
  int? _drag;

  /// Where the finger is along the bar (from its start), the width of one place, and whether a finger is on it.
  double _dx = 0, _w = 60;
  bool _touch = false;

  static const _items = <(int, IconData, String)>[
    (kTabMushaf, Icons.menu_book_rounded, 'المصحف'),
    (kTabBrowse, Icons.grid_view_rounded, 'تصفح'),
    (kTabHifz, Icons.school_rounded, kHifzName),
    (kTabMajlis, Icons.groups_rounded, 'المقرأة'),
    (kTabDurar, Icons.send_rounded, 'درر'),
    (kTabUmrah, Icons.card_giftcard_rounded, 'الجوائز'),
    (kTabListen, Icons.headphones_rounded, 'استمع'),
    (kTabLibrary, Icons.library_books_rounded, 'المكتبة'),
  ];

  static IconData iconOf(int tab) {
    for (final it in _items) {
      if (it.$1 == tab) return it.$2;
    }
    return Sf.settings_rounded;
  }

  static Color _tone(BuildContext c) => isDark(c) ? const Color(0xFFD2B27A) : const Color(0xFF8A5E24);

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final bg = dark ? const Color(0xFF161618) : const Color(0xFFFFFEFB);
    final line = dark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.07);
    final idle = dark ? const Color(0xFFEDE7D8) : const Color(0xFF1F1B14);
    final tone = _tone(context);
    final rtl = uiRtl;

    // see-through like frosted glass: the page shows faintly behind the bar
    Widget glass(Widget child, double r) => Glass(radius: r, tint: 0.8, child: child);

    Widget circle(IconData icon, VoidCallback? f, String tip, {Color? color, Widget? mark}) => Tooltip(
          message: tip,
          child: Pulse(
            low: 0.9,
            child: glass(
            InkWell(
              customBorder: const CircleBorder(),
              onTap: f,
              child: SizedBox(width: 56, height: 56, child: mark == null ? Icon(icon, size: 25, color: color ?? idle) : Center(child: mark)),
            ),
            28,
          )),
        );

    final shown = _shown;
    final cur = shown.indexWhere((e) => e.$1 == selected);
    final live = _drag != null; // the drop is awake: under the finger, or on its way to a tapped place
    Widget item((int, IconData, String) it, int i) {
      final on = live ? _drag == i : it.$1 == selected;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onTap: () {
            HapticFeedback.selectionClick();
            // the drop wakes, flies to the place, then settles into the quiet grey
            setState(() {
              _touch = false;
              _drag = i;
              _dx = (i + 0.5) * _w;
            });
            Future.delayed(const Duration(milliseconds: 380), () {
              if (mounted && !_touch) setState(() => _drag = null);
            });
            if (it.$1 != selected) _tell(it.$1);
            onTap(it.$1);
          },
          child: SizedBox.expand(
            child: AnimatedScale(
              scale: on && live ? 1.16 : 1,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (it.$1 == kTabMushaf)
                    // our golden mushaf, a little see-through
                    Opacity(opacity: on ? 0.96 : 0.84, child: Image.asset('assets/images/book_s.png', width: 34, height: 30, fit: BoxFit.contain, filterQuality: FilterQuality.medium))
                  else if (it.$1 == kTabHifz)
                    // his own drawing for «سمّع» (2027-01-01): the open book in gold with the voice in green
                    Opacity(opacity: on ? 1 : 0.88, child: Image.asset('assets/images/samme_s.png', width: 40, height: 28, fit: BoxFit.contain, filterQuality: FilterQuality.medium))
                  else if (it.$1 == kTabDurar)
                    DurarIcon(size: 28, color: on ? tone : idle)
                  else
                    if (it.$1 == kTabUmrah) KaabaLine(size: 28, color: on ? tone : idle) else Icon(it.$2, size: 28, color: on ? tone : idle),
                  const SizedBox(height: 2),
                  // seven names in the bar: a breath between each and its neighbours
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: shown.length >= 7 ? 3 : 0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tr(it.$3),
                          maxLines: 1,
                          style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w800 : FontWeight.w700, color: on ? tone : idle)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final full = Row(children: [
      Expanded(
        child: SizedBox(
          height: 70,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: glass(const SizedBox.expand(), 35)),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                child: LayoutBuilder(builder: (context, c) {
                  final w = c.maxWidth / shown.length;
                  _w = w;
                  double pos(double dx) => uiRtl ? c.maxWidth - dx : dx;
                  int at(double dx) => (pos(dx) / w).floor().clamp(0, shown.length - 1);
                  const grow = 18.0; // the drop is wider than its place, and rises above the bar
                  if (_fromAt != null) _dx = (_fromAt! + 0.5) * w;
                  final lw = live ? w + grow : w;
                  final start = live ? (_dx - lw / 2).clamp(-8.0, c.maxWidth - lw + 8.0) : (cur < 0 ? 0.0 : cur * w);
                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: (d) => setState(() {
                      _touch = true;
                      _dx = pos(d.localPosition.dx);
                      _drag = at(d.localPosition.dx);
                    }),
                    onHorizontalDragUpdate: (d) {
                      final i = at(d.localPosition.dx);
                      if (i != _drag) HapticFeedback.selectionClick();
                      setState(() {
                        _dx = pos(d.localPosition.dx);
                        _drag = i;
                      });
                    },
                    onHorizontalDragCancel: () => setState(() {
                      _touch = false;
                      _drag = null;
                    }),
                    onHorizontalDragEnd: (_) {
                      final i = _drag;
                      setState(() {
                        _touch = false;
                        _drag = null;
                      });
                      if (i != null && shown[i].$1 != selected) {
                        // the lens is already there under the finger: the next bar shows it there, and it settles
                        _mine = true;
                        navFlight.value = (shown[i].$1, shown[i].$1, DateTime.now().millisecondsSinceEpoch);
                        _mine = false;
                        onTap(shown[i].$1);
                      }
                    },
                    child: Stack(clipBehavior: Clip.none, children: [
                      // the lens: a drop of glass that follows the finger, then rests as a quiet grey
                      AnimatedPositionedDirectional(
                        duration: Duration(milliseconds: _fromAt != null ? 0 : (_touch ? 70 : (live ? 300 : 380))),
                        curve: _touch ? Curves.linear : (live ? Curves.easeOutCubic : Curves.easeOutBack),
                        start: start,
                        top: live ? -9 : 0,
                        bottom: live ? -9 : 0,
                        width: lw,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: _wake, end: live ? 1 : 0),
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                            builder: (_, t, __) => CustomPaint(painter: _DropPainter(t, dark, cur >= 0)),
                          ),
                        ),
                      ),
                      Material(type: MaterialType.transparency, child: Row(children: [for (var i = 0; i < shown.length; i++) item(shown[i], i)])),
                    ]),
                  );
                }),
              ),
            ),
          ]),
        ),
      ),
      if (showSearch) ...[
        const SizedBox(width: 8),
        circle(Sf.search_rounded, onSearch, tr('البحث')),
      ],
    ]);

    final small = SizedBox(
      height: 64,
      child: Row(children: [
        if (widget.solo)
          Tooltip(
            message: tr('إظهار الشريط'),
            child: Pulse(
              low: 0.92,
              // over «القرآن كروما»: the app's own icon sits right on the page's first tab and covers it
              // whole, in a pane as wide as that tab, so nothing of the tab shows through
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  color: (dark ? const Color(0xFF1C1C1E) : Colors.white).withValues(alpha: 0.94),
                ),
                child: glass(
                  InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: onExpand,
                    child: SizedBox(
                      width: 104,
                      height: 60,
                      child: Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.asset('assets/images/logo.png', width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 160, filterQuality: FilterQuality.medium),
                        ),
                      ),
                    ),
                  ),
                  30,
                ),
              ),
            ),
          )
        else
          circle(iconOf(selected), onExpand, 'إظهار الشريط',
              color: tone,
              mark: selected == kTabUmrah
                  ? KaabaLine(size: 27, color: tone)
                  : (selected == kTabHifz ? Image.asset('assets/images/samme_s.png', width: 36, height: 24, fit: BoxFit.contain, filterQuality: FilterQuality.medium) : null)),
        // «سمّع» has a bar of its own between the two circles, near them and not touching them
        if (widget.onSub != null && !widget.solo && selected == kTabHifz) ...[
          const SizedBox(width: 8),
          Expanded(child: HifzBar(onTap: widget.onSub!)),
          const SizedBox(width: 8),
        ] else
          const Spacer(),
        if (!widget.solo) circle(Sf.search_rounded, onSearch, tr('البحث')),
      ]),
    );

    // the bar keeps the order of the language everywhere, also over the mushaf (always right to left)
    return Directionality(
      textDirection: uiDir,
      // on a tablet the bar keeps the shape it has on a phone, in the middle, and is not stretched
      child: Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        reverseDuration: const Duration(milliseconds: 160),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.86, end: 1).animate(a),
            alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey<bool>(collapsed), child: collapsed ? small : full),
      ),
      ),
      ),
      ),
    );
  }
}

/// The bar of «سمّع»: four places of one measure, each mark in its own colour, on the same glass and with the same
/// round ends as the app's bar. The open place rests on a wash of its colour, which slides to the place pressed;
/// a finger drawn along the bar carries it, as on the app's bar.
class HifzBar extends StatefulWidget {
  final ValueChanged<int> onTap;
  const HifzBar({super.key, required this.onTap});
  @override
  State<HifzBar> createState() => _HifzBarState();
}

class _HifzBarState extends State<HifzBar> {
  int? _drag;

  void _re() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    hifzTab.addListener(_re);
    majlisOpen.addListener(_re);
    majlisVisible.addListener(_re);
    barExtra.addListener(_re);
    hifzOrder.addListener(_re);
  }

  @override
  void dispose() {
    hifzOrder.removeListener(_re);
    majlisVisible.removeListener(_re);
    barExtra.removeListener(_re);
    majlisOpen.removeListener(_re);
    hifzTab.removeListener(_re);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final idle = dark ? const Color(0xFFEDE7D8) : const Color(0xFF1F1B14);
    // while «المقرأة» is the open page its place is the marked one
    // the places in the developer's order; the page that is open is marked in the place it has among them
    final ids = hifzShown;
    final open = majlisOpen.value && ids.contains(kHifzMajlis) ? kHifzMajlis : hifzTab.value;
    final here = ids.indexOf(open) < 0 ? 0 : ids.indexOf(open);
    final at = (_drag ?? here).clamp(0, ids.length - 1);
    Color inkOf(Color c) => dark ? Color.lerp(c, Colors.white, 0.28)! : Color.lerp(c, Colors.black, 0.06)!;
    final tone = kHifzTabs[ids[at]].$3;
    return SizedBox(
      height: 64,
      child: Stack(children: [
        Positioned.fill(child: Glass(radius: 32, tint: 0.8, child: const SizedBox.expand())),
        // a breath of the open place's colour over the glass: the bar is told from the app's own at a glance
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              decoration: BoxDecoration(color: tone.withValues(alpha: dark ? 0.10 : 0.055), borderRadius: BorderRadius.circular(32)),
            ),
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: LayoutBuilder(builder: (context, c) {
              final n = ids.length;
              final w = c.maxWidth / n;
              int place(double dx) => ((uiRtl ? c.maxWidth - dx : dx) / w).floor().clamp(0, n - 1);
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (d) => setState(() => _drag = place(d.localPosition.dx)),
                onHorizontalDragUpdate: (d) {
                  final i = place(d.localPosition.dx);
                  if (i != _drag) {
                    HapticFeedback.selectionClick();
                    setState(() => _drag = i);
                  }
                },
                onHorizontalDragCancel: () => setState(() => _drag = null),
                onHorizontalDragEnd: (_) {
                  final i = _drag;
                  setState(() => _drag = null);
                  if (i != null && i != here) widget.onTap(ids[i]);
                },
                child: Stack(children: [
                  AnimatedPositionedDirectional(
                    duration: Duration(milliseconds: _drag != null ? 110 : 340),
                    curve: _drag != null ? Curves.easeOut : Curves.easeOutBack,
                    start: at * w,
                    top: 0,
                    bottom: 0,
                    width: w,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: dark ? 0.30 : 0.16),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: tone.withValues(alpha: dark ? 0.42 : 0.24)),
                        ),
                      ),
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: Row(children: [
                      for (var i = 0; i < n; i++)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: i == at,
                            label: tr(kHifzTabs[ids[i]].$2),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(28),
                              splashColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                widget.onTap(ids[i]);
                              },
                              child: SizedBox.expand(
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Icon(kHifzTabs[ids[i]].$1, size: 25, color: inkOf(kHifzTabs[ids[i]].$3)),
                                  const SizedBox(height: 2),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 3),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: ExcludeSemantics(
                                        child: Text(tr(kHifzTabs[ids[i]].$2),
                                            maxLines: 1,
                                            style: TextStyle(fontSize: 12, fontWeight: i == at ? FontWeight.w800 : FontWeight.w700, color: i == at ? inkOf(kHifzTabs[ids[i]].$3) : idle)),
                                      ),
                                    ),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ]),
              );
            }),
          ),
        ),
      ]),
    );
  }
}

/// The lens of the bar. At rest ([t] = 0) a quiet grey pill; awake ([t] = 1) a drop of glass:
/// clear in the middle, bright at the top, a thin sheen of colour round its edge, and a shadow under it.
class _DropPainter extends CustomPainter {
  final double t;
  final bool dark, rest;
  const _DropPainter(this.t, this.dark, this.rest);
  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.height / 2));
    if (rest && t < 1) {
      canvas.drawRRect(rr, Paint()..color = (dark ? Colors.white : Colors.black).withValues(alpha: (dark ? 0.12 : 0.065) * (1 - t)));
    }
    if (t <= 0) return;
    // the shadow it throws on the bar
    canvas.drawRRect(
        rr.shift(const Offset(0, 5)),
        Paint()
          ..color = Colors.black.withValues(alpha: (dark ? 0.40 : 0.16) * t)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    // the body: clear glass, brighter above
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? [Colors.white.withValues(alpha: 0.30 * t), Colors.white.withValues(alpha: 0.12 * t)]
                : [Colors.white.withValues(alpha: 0.98 * t), Colors.white.withValues(alpha: 0.72 * t)],
          ).createShader(Offset.zero & s));
    // the sheen of colour that runs round the edge of a drop
    canvas.drawRRect(
        rr.deflate(0.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..shader = SweepGradient(colors: [
            Colors.white.withValues(alpha: t),
            const Color(0xFF8FD0FF).withValues(alpha: 0.85 * t),
            Colors.white.withValues(alpha: t),
            const Color(0xFFFFB7DA).withValues(alpha: 0.75 * t),
            Colors.white.withValues(alpha: t),
            const Color(0xFFFFE19A).withValues(alpha: 0.85 * t),
            Colors.white.withValues(alpha: t),
          ]).createShader(Offset.zero & s));
    // the light caught at the top
    final hi = RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.2, 3, s.width * 0.6, s.height * 0.22), Radius.circular(s.height * 0.11));
    canvas.drawRRect(
        hi,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: (dark ? 0.30 : 0.9) * t), Colors.white.withValues(alpha: 0)],
          ).createShader(hi.outerRect));
  }

  @override
  bool shouldRepaint(_DropPainter o) => o.t != t || o.dark != dark || o.rest != rest;
}

/// The small arrow at the end of a row that leads further in: it points the way the language reads.
class FwdIcon extends StatelessWidget {
  final Color? color;
  final double? size;
  const FwdIcon({super.key, this.color, this.size});
  @override
  Widget build(BuildContext context) => Icon(
      Directionality.of(context) == TextDirection.rtl ? Sf.chevron_left_rounded : Sf.chevron_right_rounded,
      color: color,
      size: size);
}


/// The app's own button, the same everywhere: a clean rounded face with a soft shadow, like the
/// buttons over the mushaf page. [soft] is the second button beside a chief one.
class SoftButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool soft;
  final double height;

  /// What it does, for a button that is a mark alone ([label] empty).
  final String? tip;
  const SoftButton({super.key, required this.label, this.icon, this.onTap, this.soft = false, this.height = 54, this.tip});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final ink = soft ? cs.onSurface : (dark ? Colors.black : Colors.white);
    final r = BorderRadius.circular(height / 2);
    // a pane of glass: what lies behind shows through a little, blurred, with a bright edge
    final faces = soft
        ? (dark
            ? [Colors.white.withValues(alpha: 0.14), Colors.white.withValues(alpha: 0.07)]
            : [Colors.white.withValues(alpha: 0.48), Colors.white.withValues(alpha: 0.31)])
        : (dark
            ? [const Color(0xFFF6F4EF).withValues(alpha: 0.86), const Color(0xFFE6E2DA).withValues(alpha: 0.76)]
            : [const Color(0xFF332B20).withValues(alpha: 0.82), const Color(0xFF1F1B14).withValues(alpha: 0.72)]);
    final edge = soft
        ? (dark ? Colors.white.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.95))
        : Colors.white.withValues(alpha: dark ? 0.55 : 0.16);
    return Pulse(
        child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.25 : 0.09), blurRadius: 16, offset: const Offset(0, 5))],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Frost(
          sigma: 16,
          dark: dark,
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: faces),
                border: Border.all(color: edge, width: 1),
              ),
              child: InkWell(
                borderRadius: r,
                onTap: onTap,
                child: SizedBox(
                  height: height,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (icon != null) Icon(icon, color: ink, size: label.isEmpty ? 25 : 21, semanticLabel: tip),
                    if (icon != null && label.isNotEmpty) const SizedBox(width: 8),
                    if (label.isNotEmpty) Flexible(
                        child: Text(label,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: height < 44 ? 14 : 15.5, fontWeight: FontWeight.w800, color: ink))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }
}

OverlayEntry? _netEntry;
Timer? _netTimer;

/// Wherever something in the app needs the network and does not find it: a crossed network mark
/// in a pane of glass in the middle of the page, «تأكد من اتصال الشبكة» under it, gone after a few seconds.
void showNetNotice(BuildContext c, {IconData? icon, String? text}) {
  final overlay = Overlay.maybeOf(c, rootOverlay: true);
  if (overlay == null) return;
  _netTimer?.cancel();
  _netEntry?.remove();
  final dark = Theme.of(c).brightness == Brightness.dark;
  final entry = OverlayEntry(
    builder: (ctx) => Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: 0.86 + 0.14 * v, child: child)),
            child: SizedBox(
              width: 220,
              child: Glass(
                radius: 30,
                tint: 1.15,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon ?? Sf.wifi_off_rounded, size: 54, color: dark ? Colors.white : const Color(0xFF1F1B14)),
                    const SizedBox(height: 12),
                    Text(text ?? tr('تأكد من اتصال الشبكة'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: uiFont,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                            decoration: TextDecoration.none,
                            color: dark ? Colors.white : const Color(0xFF1F1B14))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _netEntry = entry;
  overlay.insert(entry);
  _netTimer = Timer(const Duration(seconds: 5), () {
    if (_netEntry == entry) {
      entry.remove();
      _netEntry = null;
    }
  });
}

/// A surah the chosen reciter has not recorded.
void showNoSurahNotice(BuildContext c) =>
    showNetNotice(c, icon: Sf.volume_off_rounded, text: '${tr('هذه السورة غير متوفرة بصوت هذا القارئ')}\n${tr('جرّب سورة أخرى')}');

/// A ring of progress that is alive: a point of light travels along what is done, and the ring breathes.
class ProgressRing extends StatefulWidget {
  final double value, size, stroke;
  final Color? color;
  final Widget? child;
  final bool alive;
  const ProgressRing({super.key, required this.value, this.size = 64, this.stroke = 7, this.color, this.child, this.alive = true});
  @override
  State<ProgressRing> createState() => _ProgressRingState();
}

class _ProgressRingState extends State<ProgressRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  Endless? _live;
  @override
  void initState() {
    super.initState();
    if (widget.alive) _live = Endless(_c, this);
  }

  @override
  void dispose() {
    _live?.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = widget.color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => CustomPaint(
            painter: _RingPainter(widget.value.clamp(0.0, 1.0), _c.value, tone, widget.stroke, isDark(context)),
            child: child,
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v, t, stroke;
  final Color tone;
  final bool dark;
  const _RingPainter(this.v, this.t, this.tone, this.stroke, this.dark);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - stroke / 2 - 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.12 : 0.07));
    final sweep = 2 * math.pi * v;
    if (v > 0) {
      canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          -math.pi / 2,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round
            ..shader = SweepGradient(transform: const GradientRotation(-math.pi / 2 - 0.12), colors: [Color.lerp(tone, Colors.white, 0.28)!, tone, tone], stops: const [0, 0.7, 1]).createShader(Rect.fromCircle(center: c, radius: r)));
    }
    // nothing done yet: a still point at the top, where the ring begins
    if (v <= 0) canvas.drawCircle(c - Offset(0, r), stroke / 2, Paint()..color = tone);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.t != t || o.tone != tone;
}

/// Keeps the bar at the bottom over the pages opened above the main sections, so it never leaves.
/// It stands aside over a dialog or a sheet, while typing, and over the pages that have their own
/// controls at the bottom (the mushaf, reciting, a chat box), which call [keepBarAway].
class BarRoutes extends NavigatorObserver {
  BarRoutes._();
  static final BarRoutes I = BarRoutes._();
  static final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

  final List<Route<dynamic>> _stack = [];
  final Set<Route<dynamic>> _away = {};

  /// Whether the bar is shown over an opened page, and whether it is drawn small.
  final ValueNotifier<bool> show = ValueNotifier<bool>(false);
  final ValueNotifier<bool> small = ValueNotifier<bool>(false);

  /// Whether the bar of the main sections is drawn small now. An opened page begins with the bar as it
  /// stood there, and hands it back as it leaves it: the bar is one bar to the eye, and it does not
  /// change its shape or move as pages come and go.
  final ValueNotifier<bool> rootSmall = ValueNotifier<bool>(false);

  /// The page just left kept the bar small by its own asking (a book): that is not handed back.
  bool _leftPinned = false;

  /// Counts the times the bar over the pages has come and gone: the bar is built anew each time, already
  /// in its shape, so it is never seen folding or opening as it appears.
  int gen = 0;

  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) => _update());

  /// Pages read from top to bottom with no buttons of their own at the bottom (a book): the bar
  /// keeps to its small buttons at the sides there, so the whole page shows.
  final Set<Route<dynamic>> _smallFor = {};

  /// Pages with tools of their own at the bottom (the verse-video maker): the bar folds to one circle with
  /// the app's mark, which opens the bar for a few seconds when pressed.
  final Set<Route<dynamic>> _soloFor = {};
  final ValueNotifier<bool> solo = ValueNotifier<bool>(false);
  bool get topSolo => _stack.isNotEmpty && _soloFor.contains(_stack.last);
  Route<dynamic>? _lastTop;

  bool get pinnedSmall => _stack.isNotEmpty && _smallFor.contains(_stack.last);

  /// Pages that are a place of the app's own bar («الجوائز»): the bar stands whole as they open, whatever shape it had
  /// where he came from (seen 2027-01-01 in a film: entered from «سمّع», whose bar is folded beside its own, the prizes
  /// opened with the bar folded to its two circles). It still folds as he reads down, like on any page.
  final Set<Route<dynamic>> _wholeFor = {};
  void wholeFor(Route<dynamic> r) => _wholeFor.add(r);
  bool get topWhole => _stack.isNotEmpty && _wholeFor.contains(_stack.last);

  void _update() {
    final top = _stack.isEmpty ? null : _stack.last;
    final v = _stack.length > 1 && top is PageRoute && !_away.contains(top);
    final moved = top != _lastTop;
    _lastTop = top;
    solo.value = top != null && _soloFor.contains(top);
    if (v != show.value) {
      gen++;
      if (v) {
        // set before the bar shows, so it is never seen in another shape first
        small.value = !_wholeFor.contains(top) && (_smallFor.contains(top) || (_stack.length == 2 && rootSmall.value) || rootTab.value == kTabHifz);
      } else if (_stack.length <= 1 && !_leftPinned) {
        rootSmall.value = small.value;
      }
      show.value = v;
    } else if (v && moved) {
      // over the pages of «سمّع» the section's own places stay in the bar, however deep the page
      small.value = !_wholeFor.contains(top) && (_smallFor.contains(top) || rootTab.value == kTabHifz);
    }
  }

  void _smallOn(BuildContext c) {
    final r = ModalRoute.of(c);
    if (r == null) return;
    _smallFor.add(r);
    if (_stack.isNotEmpty && _stack.last == r) small.value = true;
  }

  void _soloOn(BuildContext c) {
    final r = ModalRoute.of(c);
    if (r == null) return;
    _smallFor.add(r);
    _soloFor.add(r);
    if (_stack.isNotEmpty && _stack.last == r) {
      small.value = true;
      solo.value = true;
    }
  }

  void _awayFor(BuildContext c) {
    final r = ModalRoute.of(c);
    if (r == null) return;
    _away.add(r);
    _update();
  }

  void _awaySet(BuildContext c, bool away) {
    final r = ModalRoute.of(c);
    if (r == null) return;
    if (away ? _away.add(r) : _away.remove(r)) _update();
  }

  /// Back to the main sections, on the place [tab].
  void toTab(int tab) {
    final nav = navKey.currentState;
    if (nav == null) return;
    nav.popUntil((r) => r.isFirst);
    navRequest.value = tab;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _later();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _leftPinned = _smallFor.contains(route);
    _stack.remove(route);
    _away.remove(route);
    _smallFor.remove(route);
    _wholeFor.remove(route);
    // back at the main sections: the bar stays as it is, in its place, until the page has gone; only
    // then does it give way to the sections' own bar, which stands in the same place in the same shape
    // and a sheet that goes down over an opened page: the bar comes back when the sheet has gone, not over it on its way
    final a = route is ModalRoute ? route.animation : null;
    if (((_stack.length <= 1 && show.value) || route is ModalBottomSheetRoute) && a != null && a.status != AnimationStatus.dismissed) {
      var done = false;
      void end() {
        if (done) return;
        done = true;
        _update();
      }

      late AnimationStatusListener l;
      l = (st) {
        if (st == AnimationStatus.dismissed) {
          a.removeStatusListener(l);
          end();
        }
      };
      a.addStatusListener(l);
      Future<void>.delayed(const Duration(milliseconds: 900), end);
      return;
    }
    _later();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _away.remove(route);
    _smallFor.remove(route);
    _wholeFor.remove(route);
    _later();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (newRoute != null) {
      if (i >= 0) {
        _stack[i] = newRoute;
      } else {
        _stack.add(newRoute);
      }
    }
    if (oldRoute != null) _away.remove(oldRoute);
    _later();
  }
}

/// A book's page asks the bar to keep to its small buttons at the sides while it is open.
void keepBarSmall(BuildContext c) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (c.mounted) BarRoutes.I._smallOn(c);
    });

/// A page with tools of its own at the bottom asks the bar to fold to one circle with the app's mark.
void keepBarSolo(BuildContext c) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (c.mounted) BarRoutes.I._soloOn(c);
    });

/// A page with its own controls at the bottom asks the bar to stand aside while it is open.
void keepBarAway(BuildContext c) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (c.mounted) BarRoutes.I._awayFor(c);
    });

/// A page whose need changes while it is open (the children's road when the parent locks it): the bar
/// stands aside while [away] holds, and comes back when it does not.
void barAwayWhen(BuildContext c, bool away) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (c.mounted) BarRoutes.I._awaySet(c, away);
    });

/// [e] with the room of the bar added under it, so the last thing on a page is never hidden by the bar.
EdgeInsets barPad(BuildContext c, EdgeInsets e) => e.copyWith(bottom: e.bottom + MediaQuery.paddingOf(c).bottom);


/// Opens «القرآن كروما» (the verse-video maker) inside the app, in the system's in-app browser page, so it adds
/// nothing to the app's size. With a surah and an ayah it starts from that ayah; the user then picks where to stop.
Future<void> openChroma(BuildContext context, {int? surah, int? ayah, int? to}) async {
  // after its month as a guest here, the button leads to the full app's page in the store
  if (chromaExpired()) {
    await openChromaStore();
    return;
  }
  // the editor takes this app's look: light or dark, and the accent colour the user chose
  final dark = Theme.of(context).brightness == Brightness.dark;
  final c = accentOf(dark);
  String h(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  final ac = '${h(c.r)}${h(c.g)}${h(c.b)}';
  final q = 'app=tibyan&dark=${dark ? 1 : 0}&ac=$ac${surah == null ? '' : '&s=$surah&from=${ayah ?? 1}&to=${to ?? ayah ?? 1}'}';
  final u = Uri.parse('https://chromaquran.com/?$q');
  // on phones and tablets the editor is a page of this app, sharing its downloaded recitations; elsewhere it
  // opens in the system's browser page
  if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android)) {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChromaPage(url: u)));
    return;
  }
  if (!await launchUrl(u, mode: LaunchMode.inAppBrowserView)) {
    await launchUrl(u, mode: LaunchMode.externalApplication);
  }
}


/// The top of every inner page, laid out as on the main pages: the round way back at one end, the
/// name in the middle, and at the other end one pane of glass holding the page's small buttons
/// together (not loose marks, each in its own place). Buttons that are not plain marks (a menu,
/// a word) stay beside the pane as they were.
/// Under every top bar: a short fade of the bar's own colour over the page, so what scrolls under it
/// goes softly instead of being cut by a line. A bar's own lower part (its tabs) stays above it.
/// It lies behind the bar's buttons, so the soft shade under them passes over it with no line.
class _BarFade extends StatelessWidget {
  final Color? color;
  const _BarFade(this.color);

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).appBarTheme.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor;
    final fade = c.a < 0.05
        ? const SizedBox.shrink()
        : IgnorePointer(
            child: Container(
              height: 18,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c, c.withValues(alpha: 0)]),
              ),
            ),
          );
    return Stack(clipBehavior: Clip.none, children: [Positioned(left: 0, right: 0, bottom: -18, child: fade)]);
  }
}

class GlassAppBar extends AppBar {
  GlassAppBar({
    super.key,
    Widget? leading,
    bool automaticallyImplyLeading = true,
    super.title,
    List<Widget>? actions,
    PreferredSizeWidget? bottom,
    super.elevation,
    super.backgroundColor,
    super.foregroundColor,
    super.surfaceTintColor,
    super.centerTitle,
    super.titleSpacing,
    super.toolbarHeight,
    super.leadingWidth,
    bool fade = true,
  }) : super(
          clipBehavior: Clip.none,
          actions: _paneOf(actions),
          // no hard edge under the bar: it fades into the page, as everywhere in the app
          flexibleSpace: fade ? _BarFade(backgroundColor) : null,
          bottom: bottom,
          automaticallyImplyLeading: automaticallyImplyLeading,
          // the way back: one glass circle of the same size as every top button, at the page's edge
          leading: leading ?? (automaticallyImplyLeading ? const _AutoBack() : null),
        );

  static List<Widget>? _paneOf(List<Widget>? list) {
    if (list == null || list.isEmpty) return list;
    final marks = <Object>[];
    final rest = <Widget>[];
    for (final w in list) {
      if (w is PaneMarks) {
        // buttons that bring their own marks (copy and share, the size of the writing) join the pane
        marks.add(w);
      } else if (w is BarIcon) {
        marks.add((w.icon, w.onPressed, w.tooltip, w.color));
      } else if (w is IconButton && w.icon is! CrystalBack) {
        marks.add((w.icon, w.onPressed, w.tooltip, w.color));
      } else {
        rest.add(w);
      }
    }
    if (marks.isEmpty) return list;
    return [...rest, _ActionPane(marks), const SizedBox(width: 14)];
  }
}

class _AutoBack extends StatelessWidget {
  const _AutoBack();
  @override
  Widget build(BuildContext context) {
    final r = ModalRoute.of(context);
    if (r == null || !r.impliesAppBarDismissal) return const SizedBox.shrink();
    final close = r is PageRoute && r.fullscreenDialog;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14),
        child: Tooltip(
          message: MaterialLocalizations.of(context).backButtonTooltip,
          child: Pulse(
            low: 0.9,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).maybePop();
              },
              child: CrystalBack(icon: close ? Sf.close_rounded : null),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _tipped(String? tip, Widget w) => (tip == null || tip.isEmpty) ? w : Tooltip(message: tip, child: w);

/// A button of the top line that is made of marks of its own (copy and share; the size of the writing):
/// in a page's top line its marks go into the one pane of glass with the page's other marks.
abstract class PaneMarks {
  List<(Widget, VoidCallback?, String?, Color?)> marksFor(BuildContext context);
}

class _ActionPane extends StatelessWidget {
  final List<Object> items;
  const _ActionPane(this.items);
  @override
  Widget build(BuildContext context) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    final marks = <(Widget, VoidCallback?, String?, Color?)>[
      for (final it in items)
        if (it is PaneMarks) ...it.marksFor(context) else it as (Widget, VoidCallback?, String?, Color?),
    ];
    return Center(
      child: TopMorph(
        side: 'trail',
        child: Pulse(
        low: 0.94,
        // one look for every pane of buttons at the top of every page: the same glass, the same marks
        child: _BarShade(
          child: Glass(
          radius: kTopH / 2,
          near: true,
          child: SizedBox(
            height: kTopH,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (marks.length > 1) const SizedBox(width: 4),
              for (final m in marks)
                Opacity(
                  opacity: m.$2 == null ? 0.45 : 1,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: m.$2,
                    child: _tipped(
                      m.$3,
                      SizedBox(
                        width: marks.length > 1 ? 42 : kTopH,
                        height: kTopH,
                        child: IconTheme.merge(data: IconThemeData(size: kTopIcon, color: m.$4 ?? ink), child: Center(child: m.$1)),
                      ),
                    ),
                  ),
                ),
              if (marks.length > 1) const SizedBox(width: 4),
            ]),
          ),
          ),
        ),
      ),
      ),
    );
  }
}

/// The shade under a button in the top line: short and close, so the line ends cleanly
/// with no cut edge beneath the buttons.
class _BarShade extends StatelessWidget {
  final Widget child;
  final bool round;
  const _BarShade({required this.child, this.round = false});
  // the glass of the pane carries its own soft shadow, as the panes of the main pages: nothing more is added,
  // so every pane at the top looks the same
  @override
  Widget build(BuildContext context) => child;
}

/// Buttons of a page that draws its own top line, gathered in the same glass pane and at the
/// same size as the buttons of every other page.
class TopPane extends StatelessWidget {
  final List<Widget> children;
  const TopPane(this.children, {super.key});
  @override
  Widget build(BuildContext context) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    return TopMorph(side: 'trail', child: _BarShade(
      child: Glass(
        radius: kTopH / 2,
        child: SizedBox(
          height: kTopH,
          child: IconTheme.merge(
            data: IconThemeData(size: kTopIcon, color: ink),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 4),
              for (final c in children) SizedBox(width: 42, height: kTopH, child: Center(child: c)),
              const SizedBox(width: 4),
            ]),
          ),
        ),
      ),
    ));
  }
}


/// A mark or pane of marks at the top of a page that goes over to the next page with it: when a page opens,
/// the panes of the page under it fly to the places of the new page's panes, growing or shrinking on the way
/// (three marks into one circle, one into three), their marks fading out and the new ones fading in; going
/// back, the same the other way, following the finger when the page is drawn back. [side] is 'lead' for the
/// mark by the way back, 'trail' for the pane at the other end.
class TopMorph extends StatelessWidget {
  final String side;
  final Widget child;
  const TopMorph({super.key, required this.side, required this.child});
  @override
  Widget build(BuildContext context) => Hero(
        tag: 'tb-$side',
        transitionOnUserGestures: true,
        createRectTween: (a, b) => RectTween(begin: a, end: b),
        flightShuttleBuilder: _flight,
        placeholderBuilder: _rest,
        child: child,
      );

  /// While it flies its place here is empty. The system keeps the place empty after that too, under an opened
  /// page, and fills it only when it flies back; where the page went without a flight (another section was
  /// chosen from the bar), the marks were gone until the next one. So the place is empty only while a page
  /// truly moves, and the marks stand in it at all other times.
  static Widget _rest(BuildContext context, Size size, Widget child) {
    final r = ModalRoute.of(context);
    final a = r?.animation, b = r?.secondaryAnimation;
    return SizedBox.fromSize(
      size: size,
      child: a == null || b == null
          ? child
          : AnimatedBuilder(
              animation: Listenable.merge([a, b]),
              child: child,
              builder: (_, w) {
                final still = a.isCompleted && b.isDismissed;
                return IgnorePointer(ignoring: !still, child: Opacity(opacity: still ? 1 : 0, child: w));
              },
            ),
    );
  }

  static Widget _flight(BuildContext flightContext, Animation<double> animation, HeroFlightDirection dir, BuildContext fromCtx, BuildContext toCtx) {
    final from = (fromCtx.widget as Hero).child;
    final to = (toCtx.widget as Hero).child;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        // how far from the old marks to the new, whichever way the page goes
        final p = (dir == HeroFlightDirection.push ? animation.value : 1 - animation.value).clamp(0.0, 1.0);
        // in order: first the old marks go back into the glass, then the glass takes its new shape, and the
        // new marks come out of it; never the two sets at once
        final out = 1 - Curves.easeInCubic.transform((p / 0.42).clamp(0.0, 1.0));
        final inn = Curves.easeOutCubic.transform(((p - 0.5) / 0.5).clamp(0.0, 1.0));
        // the glass breathes a little while it changes shape, as a drop does
        final swell = 1 + 0.035 * math.sin(math.pi * p);
        return LayoutBuilder(builder: (context, box) {
          final r = math.min(box.maxWidth, box.maxHeight) / 2;
          Widget face(Widget w, double o, double sc, double blur) => o <= 0.01
              ? const SizedBox.shrink()
              : Opacity(
                  opacity: Curves.easeOut.transform(o),
                  child: Transform.scale(
                    scale: sc,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                      child: OverflowBox(minWidth: 0, minHeight: 0, maxWidth: double.infinity, maxHeight: double.infinity, child: IgnorePointer(child: w)),
                    ),
                  ),
                );
          return Transform.scale(
            scale: swell,
            child: Material(
              type: MaterialType.transparency,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(r),
                child: Stack(fit: StackFit.expand, children: [
                  // one glass that stretches and narrows on the way
                  Glass(radius: r, lifted: false, child: const SizedBox.expand()),
                  face(from, out, 0.55 + 0.45 * out, 6 * (1 - out)),
                  face(to, inn, 0.55 + 0.45 * inn, 6 * (1 - inn)),
                ]),
              ),
            ),
          );
        });
      },
    );
  }
}

/// Every page opens as a card coming in from the side, its corners rounded like the screen's while it moves,
/// and the page under it dims a little and slides back behind it; a pull from the edge takes it back the same way.
class CardPageTransitions extends PageTransitionsBuilder {
  const CardPageTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.of(context).disableAnimations) return child;
    // every page comes in its own place, as the app's own pages do
    return InPlacePage(primary: animation, secondary: secondaryAnimation, child: child);
  }
}

/// A pane of buttons at the top opens out of a single circle when its page comes in, the marks appearing
/// as it widens, the way a toolbar grows from one button to several on the iPhone.
class PaneOpen extends StatelessWidget {
  final Widget child;
  const PaneOpen({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          // from the width of one circle to its whole width
          widthFactor: t == 1 ? null : (0.28 + 0.72 * t).clamp(0.0, 1.0),
          child: Opacity(opacity: (0.35 + 0.65 * t).clamp(0.0, 1.0), child: child),
        ),
      ),
    );
  }
}

/// The tabs under the top of a page, as every place of the app has them: one pane of glass with a lens that
/// slides to the chosen face (in place of the old line under the chosen word). Follows the page's tab
/// controller, so swiping the faces moves the lens too.
class GlassTabs extends StatelessWidget implements PreferredSizeWidget {
  final List<String> labels;
  const GlassTabs(this.labels, {super.key});
  @override
  Size get preferredSize => const Size.fromHeight(58);
  @override
  Widget build(BuildContext context) {
    final c = DefaultTabController.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) => LensTabs(
          items: [for (final l in labels) (null, l)],
          selected: c.index,
          onChanged: (i) => c.animateTo(i),
        ),
      ),
    );
  }
}

/// The height of the clock and the island at the top of the screen, even inside a sheet
/// (a bottom sheet takes that space out of its own MediaQuery).
double screenTopInset(BuildContext c) => MediaQueryData.fromView(View.of(c)).viewPadding.top;

/// The one line every sheet of the app rises to: a little below the clock and the island, so a strip of
/// the page shows above it. Each sheet is at most this tall, the long ones open to it, the short ones
/// stand lower by what they hold.
double sheetTop(BuildContext c) => screenTopInset(c) + 70;


/// Over the bottom of a pane whose list goes on below what shows: a small round arrow of clear glass,
/// pointing down, so it is plain that there is more. It goes when the list reaches its end, and a touch
/// on it carries the list down by most of a screen.
class MoreBelow extends StatefulWidget {
  final Widget child;

  /// A tip of the app is floating over the page («تلميحة»): the arrow waits until it is closed.
  static final ValueNotifier<bool> tip = ValueNotifier(false);

  /// How high over the foot it stands: above the bar, on a page that has it.
  final double bottom;

  /// On a page of its own: it is there while the page stands at its head, and goes once he has begun to move it,
  /// so that it never covers what he is reading.
  final bool atTop;

  /// How much must be left below for it to show; and whether a press goes to the very end.
  final double over;
  final bool toEnd;

  /// How long (in thousandths of a second) there must be more below before it shows: a page still gliding shows none.
  final int wait;
  const MoreBelow({super.key, required this.child, this.bottom = 12, this.atTop = false, this.over = 12, this.toEnd = false, this.wait = 0});
  @override
  State<MoreBelow> createState() => _MoreBelowState();
}

class _MoreBelowState extends State<MoreBelow> {
  bool _more = false, _want = false;
  Timer? _late;
  BuildContext? _list;

  @override
  void dispose() {
    _late?.cancel();
    super.dispose();
  }

  bool _on(Notification n) {
    ScrollMetrics? m;
    BuildContext? c;
    if (n is ScrollMetricsNotification) {
      m = n.metrics;
      c = n.context;
    } else if (n is ScrollNotification) {
      m = n.metrics;
      c = n.context;
    }
    if (m != null && m.axis == Axis.vertical) {
      final more = m.extentAfter > widget.over && (!widget.atTop || m.pixels < 48);
      _list = c;
      if (more != _want) {
        _want = more;
        _late?.cancel();
        if (more && widget.wait > 0) {
          _late = Timer(Duration(milliseconds: widget.wait), () {
            if (mounted) setState(() => _more = _want);
          });
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _more = _want);
          });
        }
      }
    }
    return false;
  }

  void _down() {
    final c = _list;
    if (c == null) return;
    final p = Scrollable.maybeOf(c)?.position;
    if (p == null) return;
    p.animateTo(widget.toEnd ? p.maxScrollExtent : math.min(p.maxScrollExtent, p.pixels + p.viewportDimension * 0.75),
        duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<Notification>(
      onNotification: _on,
      child: Stack(children: [
        widget.child,
        PositionedDirectional(
          bottom: widget.bottom,
          start: 0,
          end: 0,
          child: Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: MoreBelow.tip,
              builder: (_, tip, arrow) => GlassFade(show: _more && !(tip && widget.atTop), from: const Offset(0, 0.4), child: arrow!),
              child: GlassCircle(Sf.arrow_downward_rounded, size: 40, onTap: _down),
            ),
          ),
        ),
      ]),
    );
  }
}
