import 'dart:async';
import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/layout.dart';
import '../services/settings.dart';

const kEmerald = Color(0xFF0F5C4A);
const kEmeraldDark = Color(0xFF0A3D31);
const kGold = Color(0xFFC9A24A);
const kGoldDeep = Color(0xFFA8832F);

const List<Color> kHighlightColors = [
  Color(0xFFFFD970),
  Color(0xFF8FD6A9),
  Color(0xFF93C2F0),
  Color(0xFFF2A0A0),
];

String ar(int n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  final s = n.toString();
  final b = StringBuffer();
  for (final c in s.codeUnits) {
    final i = c - 48;
    b.write(i >= 0 && i <= 9 ? d[i] : String.fromCharCode(c));
  }
  return b.toString();
}

class PageColors {
  final Color bg, text, accent, frame, bar, soft;
  const PageColors(this.bg, this.text, this.accent, this.frame, this.bar, this.soft);
}

PageColors pageColors(ReadTheme t) {
  switch (t) {
    case ReadTheme.day:
      return const PageColors(Color(0xFFFFFDF7), Color(0xFF1C1810), Color(0xFFA8832F), Color(0xFFC9A24A),
          Color(0xFFFFFFFF), Color(0xFFF3EEDF));
    case ReadTheme.paper:
      return const PageColors(Color(0xFFF4EAD2), Color(0xFF2D2316), Color(0xFF94701F), Color(0xFFB8913F),
          Color(0xFFF1E5C8), Color(0xFFE9DCBC));
    case ReadTheme.night:
      return const PageColors(Color(0xFF0C1210), Color(0xFFE9E3D2), Color(0xFFD6B55E), Color(0xFF7D6731),
          Color(0xFF131C19), Color(0xFF18221E));
  }
}

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

ThemeData buildTheme(bool dark) {
  final bg = dark ? const Color(0xFF0B1311) : const Color(0xFFFBF8F1); // warm cream
  final scheme = ColorScheme.fromSeed(
    seedColor: kEmerald,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: dark ? const Color(0xFF7BCBB0) : kEmerald,
    secondary: kGold,
    surface: dark ? const Color(0xFF131D1A) : const Color(0xFFFFFDF9),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: bg,
    // one family of shapes for the whole app: squared corners of a few sizes, not pills and circles
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 14.5))),
    elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 14.5))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 14.5))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 14))),
    chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: dark ? Colors.white12 : const Color(0x1F000000)),
        labelStyle: TextStyle(fontFamily: 'Tajawal', fontSize: 13, fontWeight: FontWeight.w600, color: dark ? Colors.white : const Color(0xFF1C1810))),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0, highlightElevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14), side: BorderSide(color: dark ? Colors.white10 : const Color(0x14000000)))),
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), surfaceTintColor: Colors.transparent),
    bottomSheetTheme: const BottomSheetThemeData(
        surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18)))),
    segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))))),
    snackBarTheme: SnackBarThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    dividerTheme: DividerThemeData(color: dark ? Colors.white10 : const Color(0x14000000), thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      foregroundColor: dark ? Colors.white : const Color(0xFF2A2318),
      titleTextStyle: TextStyle(
          fontFamily: 'Tajawal', fontSize: 19, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF2A2318)),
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
              color: dark ? const Color(0xFF22302B) : const Color(0xFFF3F1EC),
              elevation: 6,
              shadowColor: Colors.black38,
              shape: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(bad ? Icons.info_rounded : Icons.check_circle_rounded, color: bad ? kGoldDeep : const Color(0xFF2E8B63), size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(m,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: 'Tajawal',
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

/// Rounded square with an icon, like grouped iOS settings.
class IconSquare extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconSquare(this.icon, this.color, {super.key, this.size = 34});
  @override
  Widget build(BuildContext context) {
    // calm: a plain brown icon, no coloured box
    return SizedBox(
      width: size,
      height: size,
      child: Icon(icon, color: isDark(context) ? const Color(0xFFD2B27A) : const Color(0xFF8A5E24), size: size * 0.72),
    );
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
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(Divider(height: 1, indent: 16, endIndent: 56, color: dark ? Colors.white10 : Colors.black12));
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Text(title!,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: dark ? const Color(0xFFB9AE96) : const Color(0xFF8C8577))),
            ),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
              boxShadow: dark ? null : const [BoxShadow(color: Color(0x0F5A4020), blurRadius: 12, offset: Offset(0, 3))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: items),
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
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      leading: IconSquare(icon, color),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12.5)),
      trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_left_rounded) : null),
    );
  }
}

/// A row of selectable pills.
class Pills<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  const Pills({super.key, required this.values, required this.selected, required this.label, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          GestureDetector(
            onTap: () => onChanged(v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: v == selected ? cs.primary : cs.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(label(v),
                  style: TextStyle(
                      color: v == selected ? (isDark(context) ? Colors.black : Colors.white) : cs.primary,
                      fontWeight: FontWeight.w600)),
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
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: kGold, width: 1.6),
        color: kGold.withValues(alpha: 0.08),
      ),
      child: Text(ar(n), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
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
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.lightbulb_rounded, color: kGold, size: 40),
      title: Text(title ?? 'الذكاء الاصطناعي'),
      content: const Text('هذه الميزة قريبًا بإذن الله.', textAlign: TextAlign.center),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسنًا'))],
    ),
  );
}

/// End-of-ayah mark: the mushaf font draws the number inside its ornament.
String ayahMark(int a) => (MushafLayout.I.ready && quranFont() == 'UthmanicHafs') ? ar(a) : '﴿${ar(a)}﴾';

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


/// A request to show one of the main sections (0 browse, 1 index, 2 majlis, 3 memorize, 4 settings),
/// made from a page that sits above them, such as the mushaf.
final ValueNotifier<int?> navRequest = ValueNotifier<int?>(null);

/// The main bar of the app: a floating pill with the sections, and a round search button beside it.
class NavPill extends StatelessWidget {
  final int selected; // -1 when none of the sections is showing
  final ValueChanged<int> onTap;
  final VoidCallback onSearch;

  /// The round reciting button that stands out of the middle of the bar.
  final VoidCallback? onMic;

  /// The first place on the bar: the mushaf itself, shown with the app's own mark.
  final VoidCallback? onMushaf;

  /// True while the mushaf is the page on screen.
  final bool mushafOn;
  const NavPill(
      {super.key,
      required this.selected,
      required this.onTap,
      required this.onSearch,
      this.onMic,
      this.onMushaf,
      this.mushafOn = false});

  static const _items = <(int, IconData, IconData, String)>[
    (0, Icons.grid_view_outlined, Icons.grid_view_rounded, 'تصفح'),
    (2, Icons.groups_outlined, Icons.groups_rounded, 'المجلس'),
    (1, Icons.menu_book_outlined, Icons.menu_book_rounded, 'الفهرس'),
    (3, Icons.record_voice_over_outlined, Icons.record_voice_over_rounded, 'الحفظ'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDark(context);
    final bg = dark ? const Color(0xFF1B2623) : const Color(0xFFF1EEE6);
    final line = dark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.07);
    final idle = dark ? Colors.white70 : const Color(0xFF2B2B28);
    final shadow = [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 18, offset: const Offset(0, 6))];
    final bar = _bar(context, cs, bg, line, idle, shadow);
    if (onMic == null) return bar;
    // the button rises above the bar: the box is made taller so that all of it can be pressed
    return LayoutBuilder(builder: (context, box) {
      const d = 60.0, rise = 20.0;
      // the pill takes the width left of the search circle (62) and the gap (10), inside 12 of padding
      final pillW = box.maxWidth - 24 - (_withSearch ? 62 : 0);
      // the place under the button is 56 wide; the sections share the rest, and the button sits on that place
      final extra = onMushaf != null ? 1 : 0;
      final each = (pillW - 6 - 56) / (4 + extra);
      final before = 2 + extra; // sections that come before the place, from the reading side
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final cx = rtl
          ? box.maxWidth - 12 - 3 - before * each - 28
          : 12 + 3 + before * each + 28;
      return SizedBox(
        height: 74 + rise,
        child: Stack(children: [
          Positioned(left: 0, right: 0, bottom: 0, child: bar),
          Positioned(
            left: cx - d / 2,
            top: 0,
            child: Material(
              color: kEmerald,
              shape: const CircleBorder(side: BorderSide(color: kGold, width: 2.5)),
              elevation: 6,
              shadowColor: Colors.black54,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onMic,
                child: const SizedBox(width: d, height: d, child: Icon(Icons.mic_rounded, color: Colors.white, size: 34)),
              ),
            ),
          ),
        ]),
      );
    });
  }

  /// The round search button stands beside the bar inside the mushaf; the main pages have search at their top.
  bool get _withSearch => mushafOn || onMushaf == null;

  static Color _tone(BuildContext c) => isDark(c) ? const Color(0xFFD2B27A) : const Color(0xFF8A5E24);

  /// The mushaf place: the app's gold disc with the open mushaf and the name, darkened so it reads on the bar.
  Widget _mushafItem(ColorScheme cs, Color idle) {
    return Builder(builder: (context) {
      final on = mushafOn;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onMushaf,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: on ? _tone(context).withValues(alpha: 0.16) : Colors.transparent,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/images/nav_mushaf.png', width: 30, height: 30, filterQuality: FilterQuality.high),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('المصحف',
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 11.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? _tone(context) : idle)),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _bar(BuildContext context, ColorScheme cs, Color bg, Color line, Color idle, List<BoxShadow> shadow) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(34), boxShadow: shadow),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(34),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
              height: 66,
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
              decoration: BoxDecoration(
                  color: bg.withValues(alpha: 0.80), borderRadius: BorderRadius.circular(34), border: Border.all(color: line, width: 1.2)),
              child: Row(
                children: [
                  if (onMushaf != null) _mushafItem(cs, idle),
                  for (final it in _items) ...[
                    if (it.$1 == 1 && onMic != null)
                      // the place under the round button, with its name
                      GestureDetector(
                        onTap: onMic,
                        behavior: HitTestBehavior.opaque,
                        child: SizedBox(
                          width: 56,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text('تسميع', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _tone(context))),
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(28),
                        onTap: () => onTap(it.$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: selected == it.$1 ? _tone(context).withValues(alpha: 0.16) : Colors.transparent,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(it.$3, size: 26, color: selected == it.$1 ? _tone(context) : idle),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(it.$4,
                                    maxLines: 1,
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: selected == it.$1 ? FontWeight.w800 : FontWeight.w600,
                                        color: selected == it.$1 ? _tone(context) : idle)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
                ),
              ),
            ),
          ),
          if (_withSearch) const SizedBox(width: 10),
          if (_withSearch)
          Material(
            color: bg,
            shape: CircleBorder(side: BorderSide(color: line)),
            elevation: 5,
            shadowColor: Colors.black45,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onSearch,
              child: SizedBox(width: 52, height: 52, child: Icon(Icons.search_rounded, size: 25, color: idle)),
            ),
          ),
        ],
      ),
    );
  }
}
