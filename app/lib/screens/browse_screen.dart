import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;

import '../services/auth.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import 'adhkar_screen.dart';
import 'hijri_screen.dart';
import 'home_screen.dart';
import 'prayer_screen.dart';
import 'quran_screen.dart';

/// «تصفح»: المصحف والأذكار وأوقات الصلاة، كما في تطبيق الشيخ.
class BrowseTab extends StatelessWidget {
  final ScrollController controller;
  const BrowseTab({super.key, required this.controller});
  @override
  Widget build(BuildContext context) {
    Widget face(IconData i, Color c) => Center(child: Orb(i, c, size: 60));
    return SafeArea(
        bottom: false,
        child: ListView(controller: controller, physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: EdgeInsets.only(top: 4, bottom: barRoom(context)), children: [
          const PageHead(title: 'تصفح'),
          doorPair(
            Door(title: 'المصحف', line: 'قراءة وتلاوة وتفسير', note: 'بأصوات القرّاء، ومع علاماتك وحفظك', tone: toneQuran, art: face(CupertinoIcons.book_fill, toneQuran), onTap: () => pushPage(context, const QuranScreen())),
            Door(title: 'الأذكار', line: 'الصباح والمساء والنوم', note: 'مع العدّاد والتذكير في وقتها', tone: toneAdhkar, art: face(CupertinoIcons.sun_max_fill, toneAdhkar), onTap: () => pushPage(context, const AdhkarScreen())),
          ),
          doorPair(
            Door(title: 'أوقات الصلاة', line: 'والقبلة', note: 'تُحسب في جهازك، ولا يُرسل موقعك', tone: toneNight, art: face(CupertinoIcons.clock_fill, toneNight), onTap: () => pushPage(context, const PrayerScreen())),
            Door(title: 'التقويم الهجري', line: 'والمناسبات', note: 'كم بقي على رمضان والعيدين', tone: toneSeason, art: face(CupertinoIcons.calendar, toneSeason), onTap: () => pushPage(context, const HijriScreen())),
          ),
          const SizedBox(height: 14),
          GroupCard(children: [
            GroupTile(icon: CupertinoIcons.bookmark_fill, title: 'المحفوظات', subtitle: 'تفتح بلا إنترنت', onTap: () => pushPage(context, IdsScreen(title: 'المحفوظات', ids: () => Auth.I.saves.toList().reversed, empty: 'اضغط علامة الحفظ في أي فتوى لتجدها هنا.'))),
            GroupTile(icon: CupertinoIcons.person_2_fill, title: 'مجلس الفتوى', onTap: () => pushPage(context, const SessionsScreen())),
          ]),
        ]));
  }
}
