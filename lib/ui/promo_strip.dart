import 'dart:async';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/kalima.dart';
import '../services/kids.dart' show kKidsOn;
import '../services/promo.dart';
import '../services/rate_ask.dart';
import '../services/new_ver.dart';
import '../services/support.dart';
import '../services/use_time.dart';
import 'adhkar.dart';
import 'arena.dart';
import 'ask.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show DurarAvatar, DurraScreen;
import 'features.dart';
import 'harvest.dart';
import 'kalima.dart';
import 'khatma.dart';
import 'kids.dart' show openKids;
import 'kids_banner.dart';
import 'page_route.dart';
import '../services/notices.dart';
import '../services/settings.dart';
import 'prayer_screen.dart';
import 'promo_dev.dart' show PromoFace;
import 'support_screen.dart';
import 'umrah.dart';

/// The names of the strip's own cards, as the developer reads them in his box.
const Map<String, String> kStripNames = {
  'main': 'بطاقة الإعلان (مسابقة العمرة)',
  'harvest': 'حصادك مع القرآن',
  'samme': 'سمّع',
  'features': 'مميزات التطبيق',
  'durra': 'درّة اليوم',
  'arena': 'ميدان الحفظ',
  'kalima': 'كلمة في صورة',
  'majlis': 'المقرأة',
  'support': 'ادعم التطبيق',
  'kids': 'وضع الأطفال',
};

/// Where the button of a developer's announcement may lead: a page of the app by its name, or a link.
const List<(String, String)> kStripTo = [
  ('', 'لا يفتح شيئًا'),
  ('mushaf', 'المصحف'),
  ('listen', 'استمع'),
  ('library', 'المكتبة'),
  ('majlis', 'المقرأة'),
  ('samme', 'سمّع'),
  ('features', 'مميزات التطبيق'),
  ('durar', 'درر'),
  ('arena', 'ميدان الحفظ'),
  ('kalima', 'كلمة في صورة'),
  ('umrah', 'مسابقة العمرة'),
  ('prayer', 'أوقات الصلاة'),
  ('khatma', 'الختمة'),
  ('adhkar', 'الأذكار'),
  ('ask', 'اسأل تبيان'),
  ('support', 'ادعم التطبيق'),
  ('kids', 'وضع الأطفال'),
  ('link', 'رابط'),
];

/// The marks an announcement may carry.
const List<(String, String)> kStripArts = [('bell', 'إعلان'), ('book', 'المصحف'), ('durar', 'درر'), ('kalima', 'كلمة في صورة'), ('cup', 'الكأس')];

const _gold1 = Color(0xFFE9CF8E), _gold2 = Color(0xFFB8893A);

/// The mark of a card: a small thing with weight, tilted a little and casting a shadow, to the same
/// measure as the Umrah card's own.
class StripArt extends StatelessWidget {
  final String kind;
  const StripArt(this.kind, {super.key});

  static Widget _lift(Widget child, {double angle = -0.10, double blur = 10}) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Transform.rotate(
          angle: angle,
          child: DecoratedBox(
            decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.26), blurRadius: blur, offset: const Offset(0, 6))]),
            child: child,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const w = 78.0, h = w / 1.586;
    final r = BorderRadius.circular(w * 0.07);
    switch (kind) {
      case 'book':
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Transform.rotate(angle: -0.06, child: Image.asset('assets/images/book.png', width: 82, filterQuality: FilterQuality.medium)),
        );
      case 'durar':
        // a leaf of fine paper in a gilt frame, the word in gold ink, and three pearls under it
        const pearl = DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: Alignment(-0.35, -0.45), radius: 0.95, colors: [Color(0xFFFFFFFF), Color(0xFFF3E9D2), Color(0xFFC9B48A)], stops: [0, 0.55, 1]),
            boxShadow: [BoxShadow(color: Color(0x553A2C14), blurRadius: 1.5, offset: Offset(0, 0.8))],
          ),
          child: SizedBox(width: 5.2, height: 5.2),
        );
        Widget rule(bool left) => Container(
              width: 13,
              height: 0.8,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: left ? [_gold2.withValues(alpha: 0), _gold2] : [_gold2, _gold2.withValues(alpha: 0)]),
              ),
            );
        return _lift(
            Container(
              width: 84,
              height: 84 / 1.5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFDF6), Color(0xFFF4E8CC), Color(0xFFE6D3A8)], stops: [0, 0.6, 1]),
                border: Border.all(color: _gold2, width: 1),
              ),
              padding: const EdgeInsets.all(2.4),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(3.5), border: Border.all(color: _gold2.withValues(alpha: 0.85), width: 0.6)),
                // letters made larger in the phone's settings are brought back to the leaf
                child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (b) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9A6E1E), Color(0xFF5A3C10), Color(0xFF2E1F0A)], stops: [0, 0.55, 1]).createShader(b),
                    child: const Text('دُرَر', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 28, fontWeight: FontWeight.w700, height: 1.05, color: Colors.white)),
                  ),
                  const SizedBox(height: 1),
                  Row(mainAxisSize: MainAxisSize.min, children: [rule(true), const SizedBox(width: 3), pearl, const SizedBox(width: 3), pearl, const SizedBox(width: 3), pearl, const SizedBox(width: 3), rule(false)]),
                ])),
              ),
            ),
            blur: 12);
      case 'kalima':
        return _lift(Container(
          width: w,
          height: h,
          decoration: BoxDecoration(borderRadius: r, color: const Color(0xFF1A191C), border: Border.all(color: _gold2.withValues(alpha: 0.55), width: 0.7)),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (b) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_gold1, _gold2]).createShader(b),
              child: Image.asset('assets/kalima/title_a.png', height: 21, filterQuality: FilterQuality.medium),
            ),
            const SizedBox(height: 2),
            Image.asset('assets/kalima/title_b.png', height: 13, color: const Color(0xFFF6F3EC), filterQuality: FilterQuality.medium),
          ]),
        ));
      case 'stars':
        // five stars in the gold of the settings' own card, the middle one the largest
        const sizes = [15.0, 19.0, 24.0, 19.0, 15.0];
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final z in sizes)
              Padding(
                padding: EdgeInsets.only(bottom: (24 - z) * 0.1),
                child: Icon(Sf.star_rounded, size: z, color: const Color(0xFFF2B01E), shadows: const [Shadow(color: Color(0x553A2C14), blurRadius: 3, offset: Offset(0, 1.5))]),
              ),
          ]),
        );
      case 'samme':
        // a small card in the colour of reciting, the microphone on it and the voice beside it
        return _lift(Container(
          width: w,
          height: h,
          decoration: BoxDecoration(borderRadius: r, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF5C7A), Color(0xFFE0264C)]), border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 0.7)),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Sf.mic_rounded, size: 26, color: Colors.white),
            const SizedBox(width: 4),
            for (final v in const [9.0, 17.0, 12.0, 20.0, 10.0])
              Container(width: 3, height: v, margin: const EdgeInsets.symmetric(horizontal: 1.3), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(2))),
          ]),
        ));
      case 'features':
        // a small card with the app's features as a list on it: a mark and a line for each
        return _lift(Container(
          width: w,
          height: h,
          decoration: BoxDecoration(borderRadius: r, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFB9853A), Color(0xFF7A4F16)]), border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 0.7)),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final v in const [34.0, 26.0, 30.0])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 7, height: 7, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), borderRadius: BorderRadius.circular(2.2))),
                  const SizedBox(width: 5),
                  Container(width: v, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.82), borderRadius: BorderRadius.circular(2))),
                  SizedBox(width: 34 - v),
                ]),
              ),
          ]),
        ));
      case 'cup':
        return _lift(Container(
          width: w,
          height: h,
          decoration: BoxDecoration(borderRadius: r, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B2620), Color(0xFF14110D)]), border: Border.all(color: _gold2.withValues(alpha: 0.5), width: 0.7)),
          alignment: Alignment.center,
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (b) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_gold1, _gold2]).createShader(b),
            child: const Icon(Sf.emoji_events_rounded, size: 30, color: Colors.white),
          ),
        ));
      default:
        return TintSquare(Sf.campaign_outlined, paneTone(context), size: 50);
    }
  }
}

/// The mark of the arena's card: the three best of the day on their stand, the first in the middle, each with
/// his name small over him. While nobody has come yet today, the three of yesterday stand there, and it says so.
class _Stand extends StatelessWidget {
  final List<Map<String, dynamic>> today, yesterday;
  const _Stand(this.today, this.yesterday);

  static const double width = 98;

  /// The first of his names, short enough to stand over him: a word of address before it is passed over, and a
  /// name that means nothing without the word after it («أم»، «أبو»، «عبد») keeps that word.
  static String short(String n) {
    final w = n.trim().split(RegExp(r'\s+'));
    if (w.first.isEmpty) return '';
    const said = {'السيدة', 'السيد', 'الشيخ', 'الشيخة', 'الحاج', 'الحاجة', 'الأستاذ', 'الأستاذة', 'الدكتور', 'الدكتورة'};
    if (w.length > 1 && said.contains(w.first)) w.removeAt(0);
    const two = {'أم', 'ام', 'أبو', 'ابو', 'أبا', 'عبد', 'بنت', 'ابن', 'بن'};
    return w.length > 1 && two.contains(w.first) ? '${w[0]} ${w[1]}' : w.first;
  }

  @override
  Widget build(BuildContext context) {
    final old = today.isEmpty && yesterday.isNotEmpty;
    final top = old ? yesterday : today;
    final ink = paneInk(context);
    Widget col(int place, double size, double high, List<Color> tone) {
      final has = top.length >= place;
      final name = has ? short('${top[place - 1]['n'] ?? ''}') : '';
      return SizedBox(
        width: 31,
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
          if (name.isNotEmpty)
            SizedBox(
              height: 15,
              // wider than the step under it: over the first there is room on both sides, over the others outward
              child: OverflowBox(
                minWidth: 31,
                maxWidth: place == 1 ? 62 : 40,
                alignment: place == 1 ? Alignment.center : (place == 2 ? Alignment.centerRight : Alignment.centerLeft),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name, maxLines: 1, textDirection: TextDirection.rtl, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800, height: 1.25)),
                ),
              ),
            ),
          has
              ? Container(
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: tone[1], width: 1.4)),
                  padding: const EdgeInsets.all(1.2),
                  child: DurarAvatar('${top[place - 1]['n'] ?? ''}', size: size),
                )
              : SizedBox(height: size * 0.5),
          const SizedBox(height: 3),
          Container(
            width: 27,
            height: high,
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tone),
            ),
            child: Text(ar(place), style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.2)),
          ),
        ]),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 96,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            col(2, 19, 26, const [Color(0xFFB9C0CA), Color(0xFF9AA3AF)]),
            const SizedBox(width: 2),
            col(1, 24, 38, const [Color(0xFFD9BE7C), Color(0xFFC3A059)]),
            const SizedBox(width: 2),
            col(3, 17, 18, const [Color(0xFFCFA57E), Color(0xFFB7855A)]),
          ]),
        ),
      ),
      if (old)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(tr('متقنو أمس'), maxLines: 1, style: TextStyle(color: softInk(context), fontSize: 11, fontWeight: FontWeight.w700, height: 1.2)),
        ),
    ]);
  }
}

/// One card of the strip, ready to draw.
class _Card {
  final String id, title, text, button, note;
  final Widget? art;
  final double artWidth;
  final bool kaaba;
  final VoidCallback onTap;
  /// A card with a face of its own stands in the strip as it is.
  final Widget? face;
  const _Card(this.id, this.title, this.text, this.button, this.note, this.onTap, {this.art, this.artWidth = 84, this.kaaba = false, this.face});
}

/// At the head of «تصفح»: one wide card at a time, which gives way to the next by itself, calmly, every
/// four seconds. The Umrah contest, the quote of the day, the arena with its leaders, «كلمة في صورة»,
/// «المقرأة», and whatever the developer announces from his box. A finger turns them either way; while
/// it rests on a card the card waits, and for a while after.
class PromoStrip extends StatefulWidget {
  final ValueChanged<int> onTab;

  /// For a still picture: the strip stays on this card of its order and does not turn by itself.
  final int? still;
  const PromoStrip({super.key, required this.onTab, this.still});

  @override
  State<PromoStrip> createState() => _PromoStripState();
}

/// What makes the cards and says where each one leads: for the strip itself, and for the page that sets them all
/// one under another.
mixin StripCards<T extends StatefulWidget> on State<T> {
  /// To a section of the app.
  void openTab(int i);

  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Future<void> _link(String link) async {
    if (!link.startsWith('https://')) return;
    try {
      await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// Where an announcement's button leads; the bell's notices lead by the same names.
  void openTo(String to) => _to(to);
  void _to(String to) {
    switch (to.startsWith('https://') ? 'link' : to) {
      case 'mushaf':
        openTab(kTabMushaf);
      case 'listen':
        openTab(kTabListen);
      case 'library':
        openTab(kTabLibrary);
      case 'majlis':
        openTab(kTabMajlis);
      case 'samme':
        openTab(kTabHifz);
      case 'features':
        _go(const FeaturesScreen());
      case 'durar':
        openTab(kTabDurar);
      case 'arena':
        _go(const ArenaScreen());
      case 'kalima':
        _go(const KalimaScreen());
      case 'umrah':
        // as the bar opens it: one page of it, with the bar whole
        onUmrahTab != null ? onUmrahTab!() : _go(const UmrahScreen());
      case 'prayer':
        _go(const PrayerScreen());
      case 'khatma':
        _go(const KhatmaScreen());
      case 'adhkar':
        _go(const AdhkarScreen());
      case 'ask':
        _go(const AskScreen());
      case 'support':
        if (SupportStore.I.shown) _go(const SupportScreen());
      case 'kids':
        if (kKidsOn) openKids(context);
      case 'link':
        _link(to);
    }
  }

  /// The quote of the day: what the developer pinned, else what the readers liked most since
  /// yesterday, else one of the readers' quotes, the same one all day.
  static Durra? quoteOfDay() {
    final c = Cloud.I;
    final all = [for (final d in DurarStore.I.all) if (!c.isHidden(d)) d];
    if (all.isEmpty) return null;
    final id = '${c.pin?['id'] ?? ''}';
    if (id.isNotEmpty) {
      for (final d in all) {
        if (d.cid == id) return d;
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    Durra? b;
    for (final d in all) {
      if (d.sample || d.likes < 1 || now - d.at > 48 * 3600000) continue;
      if (b == null || d.likes > b.likes) b = d;
    }
    if (b != null) return b;
    final real = [for (final d in all) if (!d.sample) d];
    final from = real.isEmpty ? all : real;
    return from[arenaDay() % from.length];
  }

  /// «تتبدّل بعد 10 ساعات»: how long today's page of the arena stays.
  static String arenaLeft() {
    final end = DateTime.fromMillisecondsSinceEpoch((arenaDay() + 1) * 86400000 + 2 * 3600000, isUtc: true);
    final m = end.difference(DateTime.now().toUtc()).inMinutes;
    if (m >= 60) {
      final h = (m / 60).ceil();
      return '${tr('تتبدّل بعد')} ${ar(h)} ${tr(h == 1 ? 'ساعة' : (h == 2 ? 'ساعتين' : (h <= 10 ? 'ساعات' : 'ساعة')))}';
    }
    return '${tr('تتبدّل بعد')} ${ar(m < 1 ? 1 : m)} ${tr('دقيقة')}';
  }

  /// The card named [id], or null when it has nothing to show now. With [all], one the developer hid is made too.
  /// The card with the words the developer gave it, where he gave any (Arabic alone; a card with a face of its own,
  /// his announcements and the first card keep theirs, which have their own pages).
  _Card? _card(String id, {bool all = false, bool own = false}) {
    final c = _cardOwn(id, all: all);
    final w = PromoStore.I.words[id];
    if (c == null || own || w == null || w.isEmpty || c.face != null || AppSettings.I.lang != 'ar' || id == 'main' || PromoStore.I.adOf(id) != null) return c;
    return _Card(c.id, w['t'] ?? c.title, w['x'] ?? c.text, w['b'] ?? c.button, w['n'] ?? c.note, c.onTap, art: c.art, artWidth: c.artWidth, kaaba: c.kaaba);
  }

  _Card? _cardOwn(String id, {bool all = false}) {
    final ad = PromoStore.I;
    if (!all && id != 'main' && ad.hidden.contains(id)) return null;
    switch (id) {
      case 'main':
        if (all ? ad.title.trim().isEmpty : !ad.shown) return null;
        final note = !ad.umrah || ad.daysLeft == null ? '' : (ad.daysLeft! > 0 ? '${tr('بقي')} ${ar(ad.daysLeft!)} ${tr('يومًا')}' : tr('انتهت المسابقة'));
        return _Card(id, ad.title, ad.text, ad.button.isEmpty ? tr('التفاصيل') : ad.button, note, () => ad.umrah ? (onUmrahTab != null ? onUmrahTab!() : _go(const UmrahScreen())) : _link(ad.link.trim()),
            kaaba: ad.umrah, art: ad.umrah ? null : const StripArt('bell'));
      case 'harvest':
        if (!Harvest.season) return null;
        final h = Harvest.now();
        if (!h.worth) return null;
        return _Card(id, tr('حصادك مع القرآن'), h.line, tr('شاهد حصادك'), '', () => _go(const HarvestScreen()), art: StripArt._lift(const HarvestMark()));
      case 'samme':
        return _Card(id, tr(kHifzName), tr('ابدأ التسميع، واكتشف حفظك وأخطاءك.'), tr('ابدأ'), tr('بلا إنترنت'), () => openTab(kTabHifz), art: const StripArt('samme'));
      case 'features':
        // everything the app does, on a page of its own inside the app (asked 2027-01-01: in the strip, «حتى يستطيع
        // الناس يدخلوا المميزات»)
        return _Card(id, tr('مميزات التطبيق'), tr('كل ما في التطبيق في صفحة واحدة: الجديد والقديم، وتفتح كل ميزة من مكانها.'), tr('تصفّحها'), tr('جديد'), () => _go(const FeaturesScreen()), art: const StripArt('features'));
      case 'rate':
        // «قيّم التطبيق» (asked 2027-01-02): five stars, and a press goes straight to the app's page in the store, where
        // he chooses his own stars. Not for one who has only just come, nor in the children's road.
        if (!all && !RateAsk.settled) return null;
        return _Card(id, tr('قيّم التطبيق لانتشاره'), tr('تقييمك يوصل المصحف إلى غيرك. جزاك الله خيرًا.'), tr('قيّم الآن'), '', () => NewVer.open(rate: true), art: const StripArt('stars'), artWidth: 96);
      case 'durra':
        if (!kDurarOn) return null;
        final d = quoteOfDay();
        if (d == null) return null;
        return _Card(id, tr('درّة اليوم'), Cloud.I.textOf(d), tr('اقرأها'), d.title, () => _go(DurraScreen(d)), art: const StripArt('durar'));
      case 'arena':
        if (!kDurarOn) return null;
        final top = Cloud.I.arenaTop;
        final first = top.isEmpty ? '' : '${top.first['n'] ?? ''}'.trim();
        final line = top.isEmpty
            ? tr('كن أول من يتقن صفحة اليوم، واسمك في الصدارة.')
            : '${tr('سبق اليوم')} ${first.isEmpty ? tr('قارئ') : first} ${tr('بنسبة')} ${ar((top.first['p'] as num?)?.toInt() ?? 0)}%';
        return _Card(id, '${tr('ميدان الحفظ')} • ${tr('صفحة')} ${ar(arenaPage())}', line, tr('ابدأ التحدي'), arenaLeft(), () => _go(const ArenaScreen()), art: _Stand(top, Cloud.I.arenaYesterday), artWidth: _Stand.width);
      case 'kalima':
        if (!kKalimaOn) return null;
        final n = KalimaStore.I.items.length;
        return _Card(id, tr('كلمة في صورة'), tr('غريب القرآن موضّحًا بالصور، سورةً سورة.'), tr('تصفّحها'), n > 0 ? '${ar(n)} ${tr('كلمة')}' : '', () => _go(const KalimaScreen()),
            art: const StripArt('kalima'));
      case 'kids':
        if (!kKidsOn) return null;
        return _Card(id, tr('وضع الأطفال'), '', '', '', () => openKids(context), face: const KidsBanner(strip: true));
      case 'support':
        if (!SupportStore.I.shown) return null;
        return _Card(id, tr('ادعم التطبيق'), '', '', '', () => _go(const SupportScreen()), face: SupportFace(onTap: () => _go(const SupportScreen())));
      case 'majlis':
        if (!kMajlisOn) return null;
        return _Card(id, tr('المقرأة'), tr('اقرأ على شيخ مجاز، ويصحّح لك تلاوتك وحفظك.'), tr('ادخل'), '', () => openTab(kTabMajlis), art: const StripArt('book'));
    }
    final a = ad.adOf(id);
    if (a == null || (all ? a.title.trim().isEmpty : !a.live)) return null;
    return _Card(id, a.title, a.text, a.button, a.note, () => _to(a.to), art: StripArt(a.art));
  }
}

class _PromoStripState extends State<PromoStrip> with StripCards {
  static const _base = 6000;
  late final PageController _pc = PageController(initialPage: _base + (widget.still ?? 0));
  Timer? _t;
  late int _at = _base + (widget.still ?? 0);
  int _n = 0, _hands = 0, _restUntil = 0;

  @override
  void initState() {
    super.initState();
    PromoStore.I.watch();
    PromoStore.I.addListener(_again);
    if (kSupportHere) SupportStore.I.watch();
    SupportStore.I.addListener(_again);
    Cloud.I.addListener(_again);
    DurarStore.I.addListener(_again);
    DurarStore.I.load();
    if (kDurarOn) {
      Cloud.I.init().then((_) {
        Cloud.I.arenaLoad();
        _freshQuotes();
        Notices.I.start();
      });
    }
    if (widget.still == null) _t = Timer.periodic(const Duration(seconds: 1), (_) => _beat());
  }

  /// The readers' quotes are brought at most twice a day from here, so that the quote of the day is a
  /// true one even for a reader who has not opened «درر» yet.
  Future<void> _freshQuotes() async {
    try {
      final p = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - (p.getInt('stripQuotesAt') ?? 0) < 12 * 3600000) return;
      await p.setInt('stripQuotesAt', now);
      await Cloud.I.sync();
    } catch (_) {}
  }

  int _since = 0;

  /// Once a second: after four seconds of rest on a card, the next one comes.
  void _beat() {
    if (!mounted || _n < 2 || !_pc.hasClients) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_hands > 0 || now < _restUntil || !TickerMode.of(context) || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      _since = 0;
      return;
    }
    if (++_since < 4) return;
    _since = 0;
    _pc.animateToPage(_at + 1, duration: const Duration(milliseconds: 760), curve: Curves.easeInOutCubic);
  }

  void _again() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SupportStore.I.removeListener(_again);
    PromoStore.I.removeListener(_again);
    Cloud.I.removeListener(_again);
    DurarStore.I.removeListener(_again);
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  void openTab(int i) => i == kTabDurar ? navRequest.value = i : widget.onTab(i);

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final items = [for (final id in PromoStore.I.stripIds()) _card(id)].whereType<_Card>().toList();
    _n = items.length;
    // nothing to show: the page begins with what is under it
    if (items.isEmpty) return const SizedBox(height: 10);
    final one = items.length == 1;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(children: [
        SizedBox(
          height: 148,
          child: Listener(
            onPointerDown: (_) => _hands++,
            onPointerUp: (_) => _rest(),
            onPointerCancel: (_) => _rest(),
            child: PageView.builder(
              controller: _pc,
              physics: one ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (i) => setState(() => _at = i),
              itemBuilder: (_, i) {
                final it = items[i % items.length];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Pulse(
                    low: 0.98,
                    child: it.face ?? PromoFace(key: ValueKey(it.id), title: it.title, text: it.text, button: it.button, note: it.note, onTap: it.onTap, kaaba: it.kaaba, art: it.art, artWidth: it.artWidth),
                  ),
                );
              },
            ),
          ),
        ),
        // the dots: pressed, every card is seen, one under another
        if (!one || Cloud.I.isDev)
          Semantics(
            button: true,
            label: tr('كل البطاقات'),
            child: GestureDetector(
              key: const ValueKey('stripDots'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _go(const StripAllScreen()),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 10, 32, 14),
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var k = 0; k < items.length; k++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: k == _at % items.length ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(color: k == _at % items.length ? brown : brown.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(3)),
                      ),
                ]),
              ),
            ),
          )
        else
          const SizedBox(height: 10),
      ]),
    );
  }

  /// The finger left the card: it stays a while longer before the strip moves on by itself.
  void _rest() {
    if (_hands > 0) _hands--;
    _restUntil = DateTime.now().millisecondsSinceEpoch + 5000;
    _since = 0;
  }
}

// ======================================================================= every card, one under another

/// «كل البطاقات»: what turns in the strip, set still one under another. The developer, on his own account, finds
/// under each card the switch that shows it to the readers or hides it, and sees here the hidden ones too;
/// for everyone else there are the cards alone.
class StripAllScreen extends StatefulWidget {
  /// For the pictures of a test: as the developer sees it, or as a reader does.
  final bool? dev;
  const StripAllScreen({super.key, this.dev});
  @override
  State<StripAllScreen> createState() => _StripAllScreenState();
}

class _StripAllScreenState extends State<StripAllScreen> with StripCards {
  PromoStore get p => PromoStore.I;

  /// The card whose switch is being saved.
  String _busy = '';

  @override
  void openTab(int i) => BarRoutes.I.toTab(i);

  @override
  void initState() {
    super.initState();
    p.watch();
    p.addListener(_again);
    Cloud.I.addListener(_again);
    DurarStore.I.addListener(_again);
  }

  void _again() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    p.removeListener(_again);
    Cloud.I.removeListener(_again);
    DurarStore.I.removeListener(_again);
    super.dispose();
  }

  Future<void> _set(String id, bool on) async {
    if (_busy.isNotEmpty) return;
    setState(() => _busy = id);
    final ok = await p.showCard(id, on);
    if (!mounted) return;
    setState(() => _busy = '');
    if (!ok) toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) {
    final dev = widget.dev ?? Cloud.I.isDev;
    final soft = softInk(context);
    final items = [for (final id in p.stripIds()) _card(id, all: dev)].whereType<_Card>().toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('كل البطاقات'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 24)), children: [
        if (items.isEmpty) Padding(padding: const EdgeInsets.only(top: 60), child: Text(tr('لا بطاقات الآن.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: soft))),
        for (final it in items) ...[
          _one(context, it, dev),
          SizedBox(height: dev ? 18 : 14),
        ],
      ]),
    );
  }

  Widget _one(BuildContext context, _Card it, bool dev) {
    final face = it.face ?? PromoFace(key: ValueKey(it.id), title: it.title, text: it.text, button: it.button, note: it.note, onTap: it.onTap, kaaba: it.kaaba, art: it.art, artWidth: it.artWidth);
    if (!dev) return face;
    final on = p.cardOn(it.id), past = p.adOf(it.id)?.past ?? false;
    final soft = softInk(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // the hidden one is pale, as a sign that the readers do not see it
      AnimatedOpacity(duration: const Duration(milliseconds: 200), opacity: on && !past ? 1 : 0.5, child: face),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 2, 0),
        child: Row(children: [
          Expanded(
            child: Text(tr(past ? 'انتهى يومه' : (on ? 'ظاهرة للناس' : 'مخفية عن الناس')),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: past ? const Color(0xFFB3463F) : soft)),
          ),
          // the words of a card of the app's own are his to change (his announcements have their own page)
          if (it.face == null && it.id != 'main' && p.adOf(it.id) == null)
            TextButton.icon(
              onPressed: () {
                final own = _card(it.id, all: true, own: true);
                if (own != null) _go(StripWordsScreen(id: it.id, title: own.title, text: own.text, button: own.button, note: own.note, art: own.art, artWidth: own.artWidth));
              },
              icon: const Icon(Sf.edit_outlined, size: 18),
              label: Text(tr(p.words[it.id]?.isNotEmpty == true ? 'كلامك' : 'عدّل الكلام'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            )
          else if (p.adOf(it.id) != null)
            TextButton.icon(
              onPressed: () => _go(StripAdScreen(ad: p.adOf(it.id))),
              icon: const Icon(Sf.edit_outlined, size: 18),
              label: Text(tr('عدّل الكلام'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          Switch(value: on, onChanged: _busy.isEmpty ? (v) => _set(it.id, v) : null),
        ]),
      ),
    ]);
  }
}

/// The words of one of the app's own cards in the strip, as the developer wants them: what he leaves empty keeps the
/// app's own word, shown faint in its place; under them the card as everyone will see it.
class StripWordsScreen extends StatefulWidget {
  final String id, title, text, button, note;
  final Widget? art;
  final double artWidth;
  const StripWordsScreen({super.key, required this.id, required this.title, required this.text, required this.button, required this.note, this.art, this.artWidth = 84});
  @override
  State<StripWordsScreen> createState() => _StripWordsScreenState();
}

class _StripWordsScreenState extends State<StripWordsScreen> {
  late final Map<String, String> _was = PromoStore.I.words[widget.id] ?? const {};
  late final _t = TextEditingController(text: _was['t'] ?? ''), _x = TextEditingController(text: _was['x'] ?? '');
  late final _b = TextEditingController(text: _was['b'] ?? ''), _n = TextEditingController(text: _was['n'] ?? '');
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_t, _x, _b, _n]) {
      c.dispose();
    }
    super.dispose();
  }

  String _or(TextEditingController c, String own) => c.text.trim().isEmpty ? own : c.text.trim();

  Future<void> _save(Map<String, String> w) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await PromoStore.I.saveWords(widget.id, w);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
    toast(context, tr(w.values.every((v) => v.trim().isEmpty) ? 'رجع كلام التطبيق' : 'حُفظ، ويراه الناس الآن'));
    Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, String label, String own, {int lines = 1, int max = 60}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: 1,
          maxLines: lines,
          maxLength: max,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr(label), hintText: own, floatingLabelBehavior: FloatingLabelBehavior.always, counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr(kStripNames[widget.id] ?? 'كلام البطاقة'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 30)), children: [
        Text(tr('اكتب ما تريد أن يظهر على هذه البطاقة. ما تتركه فارغًا يبقى على كلام التطبيق الظاهر باهتًا في مكانه. كلامك يظهر بالعربية، واللغات الأخرى تبقى على ترجمتها.'),
            style: TextStyle(fontSize: 12.5, height: 1.8, color: soft)),
        const SizedBox(height: 14),
        _field(_t, 'العنوان', widget.title, max: 40),
        _field(_x, 'السطر تحته', widget.text, lines: 3, max: 120),
        _field(_b, 'الزر', widget.button, max: 18),
        _field(_n, 'الكلمة الصغيرة بجانب الزر', widget.note.isEmpty ? tr('لا شيء') : widget.note, max: 18),
        Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 8), child: Text(tr('كما ستظهر'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft))),
        IgnorePointer(
          child: PromoFace(
              title: _or(_t, widget.title), text: _or(_x, widget.text), button: _or(_b, widget.button), note: _or(_n, widget.note), onTap: () {}, art: widget.art, artWidth: widget.artWidth),
        ),
        const SizedBox(height: 18),
        SoftButton(
            label: tr(_busy ? 'جارٍ الحفظ…' : 'احفظ'),
            icon: Sf.check_rounded,
            onTap: _busy ? null : () => _save({'t': _t.text, 'x': _x.text, 'b': _b.text, 'n': _n.text})),
        if (_was.isNotEmpty)
          TextButton(onPressed: _busy ? null : () => _save(const {}), child: Text(tr('أعد كلام التطبيق'), style: TextStyle(color: soft, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

// ======================================================================= the developer's «بطاقات الشريط»

/// In the developer's box: every card of the strip with a switch that shows or hides it and arrows
/// that move it, and his own announcements, which he writes, changes, hides and brings back here.
class StripDevScreen extends StatefulWidget {
  const StripDevScreen({super.key});
  @override
  State<StripDevScreen> createState() => _StripDevScreenState();
}

class _StripDevScreenState extends State<StripDevScreen> {
  PromoStore get p => PromoStore.I;

  @override
  void initState() {
    super.initState();
    p.watch();
    p.addListener(_again);
  }

  void _again() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    p.removeListener(_again);
    super.dispose();
  }

  Future<void> _done(Future<bool> f) async {
    final ok = await f;
    if (mounted && !ok) toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
  }

  void _move(List<String> ids, int i, int by) {
    final j = i + by;
    if (j < 0 || j >= ids.length) return;
    final l = [...ids];
    final x = l.removeAt(i);
    l.insert(j, x);
    _done(p.saveStrip(order: l));
  }

  void _toggle(String id, bool on) {
    final a = p.adOf(id);
    if (a != null) {
      _done(p.saveStrip(ads: [for (final x in p.ads) x.id == id ? x.copy(on: on) : x]));
    } else {
      _done(p.saveStrip(hidden: on ? (p.hidden.where((x) => x != id).toList()) : [...p.hidden.where((x) => x != id), id]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    final ids = p.stripIds();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('بطاقات الشريط'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 30)), children: [
        Text(tr('هذه بطاقات الشريط المتحرك في أعلى «تصفح»، بترتيبها. أظهر ما تشاء وأخفِ، وحرّك بالسهمين، واكتب إعلانك فيظهر للناس فورًا.'),
            style: TextStyle(fontSize: 12.5, height: 1.8, color: soft)),
        const SizedBox(height: 10),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            for (var i = 0; i < ids.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 14, endIndent: 14, color: cs.outlineVariant.withValues(alpha: 0.4)),
              _row(context, ids, i),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        SoftButton(label: tr('أضف إعلانًا'), icon: Sf.add_rounded, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StripAdScreen()))),
        const SizedBox(height: 10),
        Text(tr('الإعلان الذي تخفيه أو ينتهي يومه يبقى هنا، وتعيده متى شئت. وبطاقة مسابقة العمرة تُضبط من «بطاقة الإعلان والسحب».'),
            style: TextStyle(fontSize: 12, height: 1.8, color: soft)),
      ]),
    );
  }

  Widget _row(BuildContext context, List<String> ids, int i) {
    final id = ids[i];
    final a = p.adOf(id);
    final soft = softInk(context);
    final on = a != null ? a.on : (id == 'main' ? p.on : !p.hidden.contains(id));
    final name = a != null ? (a.title.trim().isEmpty ? tr('إعلان بلا عنوان') : a.title) : tr(kStripNames[id] ?? id);
    final sub = a == null ? tr('من بطاقات التطبيق') : (a.past ? tr('انتهى يومه') : (a.ends.trim().isEmpty ? tr('إعلانك') : '${tr('إعلانك')} • ${tr('ينتهي')} ${a.ends.trim()}'));
    return InkWell(
      onTap: a == null ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StripAdScreen(ad: a))),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.6)),
              Text(sub, style: TextStyle(fontSize: 12, color: a != null && a.past ? const Color(0xFFB3463F) : soft)),
            ]),
          ),
          IconButton(visualDensity: VisualDensity.compact, tooltip: tr('إلى الأعلى'), onPressed: i == 0 ? null : () => _move(ids, i, -1), icon: const Icon(Sf.keyboard_arrow_up_rounded, size: 22)),
          IconButton(visualDensity: VisualDensity.compact, tooltip: tr('إلى الأسفل'), onPressed: i == ids.length - 1 ? null : () => _move(ids, i, 1), icon: const Icon(Sf.keyboard_arrow_down_rounded, size: 22)),
          // the main card's own switch is in its own page, with the rest of the contest
          if (id == 'main') Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: Text(tr(on ? 'ظاهرة' : 'مخفية'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft))) else Switch(value: on, onChanged: (v) => _toggle(id, v)),
        ]),
      ),
    );
  }
}

/// One announcement: its words, where its button leads, its mark and its last day, and under them the
/// card as everyone will see it.
class StripAdScreen extends StatefulWidget {
  final StripAd? ad;
  const StripAdScreen({super.key, this.ad});
  @override
  State<StripAdScreen> createState() => _StripAdScreenState();
}

class _StripAdScreenState extends State<StripAdScreen> {
  late final _title = TextEditingController(text: widget.ad?.title ?? '');
  late final _text = TextEditingController(text: widget.ad?.text ?? '');
  late final _button = TextEditingController(text: widget.ad?.button ?? 'جرّبها');
  late final _note = TextEditingController(text: widget.ad?.note ?? 'جديد');
  late final _ends = TextEditingController(text: widget.ad?.ends ?? '');
  late final _linkC = TextEditingController(text: (widget.ad?.to ?? '').startsWith('https://') ? widget.ad!.to : '');
  late String _to = (widget.ad?.to ?? '').startsWith('https://') ? 'link' : (widget.ad?.to ?? '');
  late String _art = widget.ad?.art ?? 'bell';
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _text, _button, _note, _ends, _linkC]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, {String hint = '', int lines = 1, int max = 60}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          maxLines: lines,
          maxLength: max,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr(label), hintText: hint.isEmpty ? null : tr(hint), counterText: ''),
        ),
      );

  Future<void> _save() async {
    final p = PromoStore.I;
    final link = _linkC.text.trim();
    if (_title.text.trim().isEmpty) return toast(context, tr('اكتب عنوان الإعلان أولًا'));
    if (_to == 'link' && !link.startsWith('https://')) return toast(context, tr('الرابط يبدأ بـ https://'));
    if (_ends.text.trim().isNotEmpty && DateTime.tryParse(_ends.text.trim()) == null) return toast(context, tr('اكتب آخر يوم هكذا: 2027-01-31'));
    final a = StripAd(
        id: widget.ad?.id ?? 'a${DateTime.now().millisecondsSinceEpoch}',
        title: _title.text,
        text: _text.text,
        button: _button.text,
        note: _note.text,
        art: _art,
        to: _to == 'link' ? link : _to,
        ends: _ends.text,
        on: widget.ad?.on ?? true);
    setState(() => _busy = true);
    final had = p.ads.any((x) => x.id == a.id);
    final ok = await p.saveStrip(ads: had ? [for (final x in p.ads) x.id == a.id ? a : x] : [...p.ads, a]);
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, tr(ok ? 'نُشر، ويراه الجميع الآن' : 'تعذّر الحفظ، تأكد من الإنترنت'));
    if (ok) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف الإعلان؟')),
        content: Text(tr('يُحذف نهائيًّا ولا يرجع. إن أردت أن تعيده لاحقًا فأخفِه بمفتاحه بدل حذفه.'), style: const TextStyle(height: 1.8)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('احذف'))),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final p = PromoStore.I;
    final ok = await p.saveStrip(ads: [for (final x in p.ads) if (x.id != widget.ad!.id) x], order: [for (final x in p.stripIds()) if (x != widget.ad!.id) x]);
    if (!mounted) return;
    if (ok) Navigator.pop(context);
    toast(context, tr(ok ? 'حُذف الإعلان' : 'تعذّر الحذف، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final brown = brownOf(context);
    Widget chips(List<(String, String)> all, String at, ValueChanged<String> pick) => Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in all)
            ChoiceChip(
              label: Text(tr(e.$2)),
              selected: at == e.$1,
              showCheckmark: false,
              selectedColor: brown.withValues(alpha: 0.16),
              onSelected: (_) => setState(() => pick(e.$1)),
            ),
        ]);
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 8), child: Text(tr(t), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)));
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr(widget.ad == null ? 'إعلان جديد' : 'تعديل الإعلان'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 30)), children: [
        _field(_title, 'العنوان', hint: 'مثل: ميزة جديدة: الوضع الفضّي', max: 40),
        _field(_text, 'السطر تحته', hint: 'سطر أو سطران', lines: 2, max: 110),
        _field(_button, 'كلمة الزر', hint: 'مثل: جرّبها', max: 18),
        _field(_note, 'الكتابة الصغيرة بجانب الزر', hint: 'مثل: جديد', max: 24),
        head('الزر يفتح'),
        chips(kStripTo, _to, (v) => _to = v),
        if (_to == 'link') Padding(padding: const EdgeInsets.only(top: 12), child: _field(_linkC, 'الرابط', hint: 'https://', max: 300)),
        const SizedBox(height: 10),
        head('الرسمة'),
        chips(kStripArts, _art, (v) => _art = v),
        const SizedBox(height: 14),
        _field(_ends, 'آخر يوم يظهر فيه (اختياري)', hint: '2027-01-31', max: 10),
        head('كما سيظهر'),
        IgnorePointer(
          child: PromoFace(title: _title.text.trim().isEmpty ? tr('العنوان') : _title.text.trim(), text: _text.text.trim(), button: _button.text.trim(), note: _note.text.trim(), art: StripArt(_art)),
        ),
        const SizedBox(height: 16),
        SoftButton(label: tr(_busy ? 'جارٍ الحفظ…' : (widget.ad == null ? 'انشر' : 'احفظ')), icon: Sf.check_rounded, onTap: _busy ? null : _save),
        if (widget.ad != null) ...[
          const SizedBox(height: 10),
          SoftButton(label: tr('احذف الإعلان'), soft: true, height: 46, onTap: _busy ? null : _delete),
        ],
      ]),
    );
  }
}
