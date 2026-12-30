// The pages of the app, each opened alone. Written by a script.
// ignore_for_file: library_prefixes, prefer_const_constructors
import 'package:flutter/widgets.dart';
import 'package:smart_mushaf/data/browse_data.dart';
import 'package:smart_mushaf/data/kutub.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/ui/about_screen.dart' as about_screen;
import 'package:smart_mushaf/ui/account.dart' as account;
import 'package:smart_mushaf/ui/adhkar.dart' as adhkar;
import 'package:smart_mushaf/ui/ads_dev.dart' as ads_dev;
import 'package:smart_mushaf/ui/arena.dart' as arena;
import 'package:smart_mushaf/ui/ask.dart' as ask;
import 'package:smart_mushaf/ui/asma.dart' as asma;
import 'package:smart_mushaf/ui/ayah_day.dart' as ayah_day;
import 'package:smart_mushaf/ui/ayah_sheet.dart' as ayah_sheet;
import 'package:smart_mushaf/ui/dev_link.dart' as dev_link;
import 'package:smart_mushaf/ui/durar.dart' as durar;
import 'package:smart_mushaf/ui/durar_account.dart' as durar_account;
import 'package:smart_mushaf/ui/durar_forum.dart' as durar_forum;
import 'package:smart_mushaf/ui/durar_how.dart' as durar_how;
import 'package:smart_mushaf/ui/durar_more.dart' as durar_more;
import 'package:smart_mushaf/ui/extras.dart' as extras;
import 'package:smart_mushaf/ui/fiqh_book.dart' as fiqh_book;
import 'package:smart_mushaf/ui/hajuri.dart' as hajuri;
import 'package:smart_mushaf/ui/harvest.dart' as harvest;
import 'package:smart_mushaf/ui/help_screen.dart' as help_screen;
import 'package:smart_mushaf/ui/hifz_extras.dart' as hifz_extras;
import 'package:smart_mushaf/ui/hifz_method.dart' as hifz_method;
import 'package:smart_mushaf/ui/hifz_plan.dart' as hifz_plan;
import 'package:smart_mushaf/ui/home.dart' as home;
import 'package:smart_mushaf/ui/index_screen.dart' as index_screen;
import 'package:smart_mushaf/ui/kalima.dart' as kalima;
import 'package:smart_mushaf/ui/khatma.dart' as khatma;
import 'package:smart_mushaf/ui/kids.dart' as kids;
import 'package:smart_mushaf/ui/kutub.dart' as kutub;
import 'package:smart_mushaf/ui/library.dart' as librarry;
import 'package:smart_mushaf/ui/licenses.dart' as licenses;
import 'package:smart_mushaf/ui/listen.dart' as listen;
import 'package:smart_mushaf/ui/majlis.dart' as majlis;
import 'package:smart_mushaf/ui/majlis_codes.dart' as majlis_codes;
import 'package:smart_mushaf/ui/majlis_pay.dart' as majlis_pay;
import 'package:smart_mushaf/ui/majlis_plus.dart' as majlis_plus;
import 'package:smart_mushaf/ui/memorize.dart' as memorize;
import 'package:smart_mushaf/ui/more_screen.dart' as more_screen;
import 'package:smart_mushaf/ui/mukhtasar_audio.dart' as mukhtasar_audio;
import 'package:smart_mushaf/ui/notifications_screen.dart' as notifications_screen;
import 'package:smart_mushaf/ui/player.dart' as player;
import 'package:smart_mushaf/ui/prayer_screen.dart' as prayer_screen;
import 'package:smart_mushaf/ui/promo_dev.dart' as promo_dev;
import 'package:smart_mushaf/ui/promo_strip.dart' as promo_strip;
import 'package:smart_mushaf/ui/quiz.dart' as quiz;
import 'package:smart_mushaf/ui/quran_counts.dart' as quran_counts;
import 'package:smart_mushaf/ui/reader.dart' as reader;
import 'package:smart_mushaf/ui/readers_dev.dart' as readers_dev;
import 'package:smart_mushaf/ui/reciters_screen.dart' as reciters_screen;
import 'package:smart_mushaf/ui/report.dart' as report;
import 'package:smart_mushaf/ui/search.dart' as search;
import 'package:smart_mushaf/ui/settings_screen.dart' as settings_screen;
import 'package:smart_mushaf/ui/share_image.dart' as share_image;
import 'package:smart_mushaf/ui/smart_tafsir.dart' as smart_tafsir;
import 'package:smart_mushaf/ui/stats.dart' as stats;
import 'package:smart_mushaf/ui/tasmee.dart' as tasmee;
import 'package:smart_mushaf/ui/tasmee_modes.dart' as tasmee_modes;
import 'package:smart_mushaf/ui/tests_hub.dart' as tests_hub;
import 'package:smart_mushaf/ui/today.dart' as today;
import 'package:smart_mushaf/ui/tools.dart' as tools;
import 'package:smart_mushaf/ui/topics_screen.dart' as topics_screen;
import 'package:smart_mushaf/ui/umrah.dart' as umrah;
import 'package:smart_mushaf/ui/weekly_goals.dart' as weekly_goals;
import 'package:smart_mushaf/ui/welcome.dart' as welcome;

final Map<String, Widget Function()> allPages = {
  'about_screen.AboutScreen': () => about_screen.AboutScreen(),
  'about_screen.LegalScreen': () => about_screen.LegalScreen(),
  'about_screen.ShareAppScreen': () => about_screen.ShareAppScreen(),
  'account.AccountScreen': () => account.AccountScreen(),
  'adhkar.AdhkarScreen': () => adhkar.AdhkarScreen(),
  'adhkar.DuaScreen': () => adhkar.DuaScreen(),
  'adhkar.QuranDuaScreen': () => adhkar.QuranDuaScreen(),
  'adhkar.SunnahDuaScreen': () => adhkar.SunnahDuaScreen(),
  'ads_dev.AdsDevScreen': () => ads_dev.AdsDevScreen(),
  'arena.ArenaScreen': () => arena.ArenaScreen(),
  'ask.AskScreen': () => ask.AskScreen(),
  'asma.AsmaScreen': () => asma.AsmaScreen(),
  'ayah_day.AyahDayScreen': () => ayah_day.AyahDayScreen(),
  'dev_link.DevLinkScreen': () => dev_link.DevLinkScreen(),
  'durar.DurarScreen': () => durar.DurarScreen(),
  'durar_account.DurarTermsScreen': () => durar_account.DurarTermsScreen(),
  'durar_account.BlockedScreen': () => durar_account.BlockedScreen(),
  'durar_forum.ForumScreen': () => durar_forum.ForumScreen(),
  'durar_forum.ForumAdminScreen': () => durar_forum.ForumAdminScreen(),
  'durar_forum.ReportsScreen': () => durar_forum.ReportsScreen(),
  'durar_forum.BansScreen': () => durar_forum.BansScreen(),
  'durar_forum.ModsScreen': () => durar_forum.ModsScreen(),
  'durar_forum.InboxScreen': () => durar_forum.InboxScreen(),
  'durar_forum.DevBoxScreen': () => durar_forum.DevBoxScreen(),
  'durar_how.DurarHowScreen': () => durar_how.DurarHowScreen(),
  'durar_more.CollectionsScreen': () => durar_more.CollectionsScreen(),
  'durar_more.QowScreen': () => durar_more.QowScreen(),
  'durar_more.NotifScreen': () => durar_more.NotifScreen(),
  'durar_more.ChallengeNewScreen': () => durar_more.ChallengeNewScreen(),
  'durar_more.MedalsScreen': () => durar_more.MedalsScreen(),
  'durar_more.FaceReviewScreen': () => durar_more.FaceReviewScreen(),
  'durar_more.DevToolsScreen': () => durar_more.DevToolsScreen(),
  'durar_more.ChRequestsScreen': () => durar_more.ChRequestsScreen(),
  'extras.NotesScreen': () => extras.NotesScreen(),
  'extras.FirstWordsScreen': () => extras.FirstWordsScreen(),
  'fiqh_book.FiqhBookScreen': () => fiqh_book.FiqhBookScreen(),
  'hajuri.HajuriTafsirScreen': () => hajuri.HajuriTafsirScreen(),
  'harvest.HarvestScreen': () => harvest.HarvestScreen(),
  'help_screen.HelpScreen': () => help_screen.HelpScreen(),
  'hifz_extras.AchievementsScreen': () => hifz_extras.AchievementsScreen(),
  'hifz_extras.BackupScreen': () => hifz_extras.BackupScreen(),
  'hifz_method.HifzMethodScreen': () => hifz_method.HifzMethodScreen(),
  'hifz_plan.HifzPlanScreen': () => hifz_plan.HifzPlanScreen(),
  'index_screen.IndexScreen': () => index_screen.IndexScreen(),
  'kalima.KalimaScreen': () => kalima.KalimaScreen(),
  'khatma.KhatmaScreen': () => khatma.KhatmaScreen(),
  'khatma.KhatmaDetailScreen': () => khatma.KhatmaDetailScreen(),
  'kutub.KutubScreen': () => kutub.KutubScreen(),
  'library.AudioTafsirScreen': () => librarry.AudioTafsirScreen(),
  'library.LibraryScreen': () => librarry.LibraryScreen(),
  'licenses.LicensesScreen': () => licenses.LicensesScreen(),
  'listen.ListenScreen': () => listen.ListenScreen(),
  'majlis.MajlisScreen': () => majlis.MajlisScreen(),
  'majlis.MyMajlisScreen': () => majlis.MyMajlisScreen(),
  'majlis_codes.StudentCodesScreen': () => majlis_codes.StudentCodesScreen(),
  'majlis_pay.PaymentsScreen': () => majlis_pay.PaymentsScreen(),
  'majlis_plus.LessonsScreen': () => majlis_plus.LessonsScreen(),
  'memorize.MemorizeScreen': () => memorize.MemorizeScreen(),
  'more_screen.HifzMapScreen': () => more_screen.HifzMapScreen(),
  'mukhtasar_audio.MukhtasarAudioScreen': () => mukhtasar_audio.MukhtasarAudioScreen(),
  'notifications_screen.NotificationsScreen': () => notifications_screen.NotificationsScreen(),
  'player.NowPlayingPage': () => player.NowPlayingPage(),
  'player.WatchBgDevScreen': () => player.WatchBgDevScreen(),
  'player.BgNetSearchScreen': () => player.BgNetSearchScreen(),
  'prayer_screen.PrayerScreen': () => prayer_screen.PrayerScreen(),
  'prayer_screen.PrayerSettingsScreen': () => prayer_screen.PrayerSettingsScreen(),
  'promo_dev.PromoDevScreen': () => promo_dev.PromoDevScreen(),
  'promo_dev.UmrahFlagsScreen': () => promo_dev.UmrahFlagsScreen(),
  'promo_dev.ErrsScreen': () => promo_dev.ErrsScreen(),
  'promo_dev.UmrahStatsScreen': () => promo_dev.UmrahStatsScreen(),
  'promo_strip.StripDevScreen': () => promo_strip.StripDevScreen(),
  'promo_strip.StripAdScreen': () => promo_strip.StripAdScreen(),
  'quran_counts.QuranCountsScreen': () => quran_counts.QuranCountsScreen(),
  'readers_dev.ReadersScreen': () => readers_dev.ReadersScreen(),
  'reciters_screen.RecitersScreen': () => reciters_screen.RecitersScreen(),
  'report.WeeklyReportScreen': () => report.WeeklyReportScreen(),
  'search.SearchScreen': () => search.SearchScreen(),
  'settings_screen.SettingsScreen': () => settings_screen.SettingsScreen(),
  'settings_screen.RiwayatScreen': () => settings_screen.RiwayatScreen(),
  'settings_screen.TafsirsScreen': () => settings_screen.TafsirsScreen(),
  'smart_tafsir.SmartTafsirScreen': () => smart_tafsir.SmartTafsirScreen(),
  'smart_tafsir.AsbabScreen': () => smart_tafsir.AsbabScreen(),
  'stats.StatsScreen': () => stats.StatsScreen(),
  'tasmee_modes.TasmeeModesScreen': () => tasmee_modes.TasmeeModesScreen(),
  'tasmee_modes.SmartReviewScreen': () => tasmee_modes.SmartReviewScreen(),
  'tasmee_modes.PageLinkScreen': () => tasmee_modes.PageLinkScreen(),
  'tasmee_modes.AlikeScreen': () => tasmee_modes.AlikeScreen(),
  'tasmee_modes.JuzExamScreen': () => tasmee_modes.JuzExamScreen(),
  'tests_hub.TestsScreen': () => tests_hub.TestsScreen(),
  'today.TodayEditScreen': () => today.TodayEditScreen(),
  'tools.TasbihScreen': () => tools.TasbihScreen(),
  'tools.HijriScreen': () => tools.HijriScreen(),
  'tools.ZakatScreen': () => tools.ZakatScreen(),
  'tools.QadaScreen': () => tools.QadaScreen(),
  'topics_screen.TopicsScreen': () => topics_screen.TopicsScreen(),
  'umrah.UmrahScreen': () => umrah.UmrahScreen(),
  'weekly_goals.WeeklyGoalsScreen': () => weekly_goals.WeeklyGoalsScreen(),
  'home.HomeScreen': () => home.HomeScreen(onTab: (_) {}),
  'more.MoreScreen': () => more_screen.MoreScreen(onTab: (_) {}),
  'asma.NameScreen': () => const asma.NameScreen(index: 3),
  'ayah_sheet.LibraryScreen': () => const ayah_sheet.LibraryScreen(g: 262),
  'durar.DurarSheikhScreen': () => const durar.DurarSheikhScreen(name: 'السعدي'),
  'durar.DurarProfileScreen': () => const durar.DurarProfileScreen(name: 'قارئ'),
  'kutub.KitabScreen': () => const kutub.KitabScreen(id: kAsbabBook),
  'quiz.QuizScreen0': () => const quiz.QuizScreen(kind: 0),
  'quiz.QuizScreen1': () => const quiz.QuizScreen(kind: 1),
  'quiz.QuizScreen2': () => const quiz.QuizScreen(kind: 2),
  'quiz.QuizScreen3': () => const quiz.QuizScreen(kind: 3),
  'reader.MushafScreen': () => const reader.MushafScreen(page: 3),
  'reader.MushafScreen604': () => const reader.MushafScreen(page: 604),
  'tasmee.TasmeeScreen': () => const tasmee.TasmeeScreen(page: 5),
  'tasmee.Range': () => const tasmee.TasmeeScreen(page: 3, fromG: 12, toG: 20, rangeName: "ربط الصفحات"),
  'share_image.ShareImageScreen': () => const share_image.ShareImageScreen(g: 262),
  'welcome.WelcomeScreen': () => welcome.WelcomeScreen(onDone: () {}),
  'reciters.ReciterSurahsScreen': () => reciters_screen.ReciterSurahsScreen(r: Reciters.I.perAyah.first),
  'memorize.VoiceTestScreen': () => const memorize.VoiceTestScreen(fromG: 10, toG: 14),
  'memorize.HideTestScreen': () => const memorize.HideTestScreen(fromG: 10, toG: 14),
  'adhkar.DhikrScreen': () => adhkar.DhikrScreen(cat: AdhkarData.I.cats.first),
  'adhkar.DhikrScreenB': () => adhkar.DhikrScreen(cat: AdhkarData.I.cats[7]),
  'fiqh_book.FiqhPageScreen': () => const fiqh_book.FiqhPageScreen(start: 4),
  'player.Watch': () => const player.NowPlayingPage(watch: true),
  'kids.KidsIntro': () => const kids.KidsIntro(),
  'kids.KidsMap': () => const kids.KidsMap(),
  'kids.KidsParent': () => const kids.KidsParent(),
  'kids.KidsPinGuide': () => const kids.KidsPinGuide(),
  'stats.StatsScreen1': () => const stats.StatsScreen(kind: 1),
  'stats.StatsScreen2': () => const stats.StatsScreen(kind: 2),
  'listen.ReciterListScreen': () => listen.ReciterListScreen(title: 'قائمة', list: Reciters.I.perAyah),
};
