// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/rate_ask.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';

/// When the phone's rating card is asked for (since 2027-01-02): never in the first week; after a week for one who
/// opened the app on six of its days, just after something he completes; at an opening only for one who is there daily.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var asked = 0;
  Future<void> begin(double daysAgo, {int step = 0, int days = 0}) async {
    asked = 0;
    RateAsk.child = () => false;
    final now = DateTime.now();
    final first = now.millisecondsSinceEpoch ~/ 1000 - (daysAgo * 86400).round();
    SharedPreferences.setMockInitialValues({
      if (daysAgo >= 0) 'x_rvFirst': first,
      'x_rvStep': step,
      // today is counted already, so an opening adds nothing to his days
      if (days > 0) 'x_rvDays': days,
      if (days > 0) 'x_rvDay': (now.millisecondsSinceEpoch + now.timeZoneOffset.inMilliseconds) ~/ 86400000,
    });
    await AppSettings.I.init();
    await UserStore.I.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('dev.britannio.in_app_review'), (c) async {
      if (c.method == 'isAvailable') return true;
      if (c.method == 'requestReview') asked++;
      return null;
    });
  }

  Future<void> wait() => Future.delayed(const Duration(milliseconds: 2900));

  test('before the settings are read nothing breaks', () => RateAsk.joy());

  test('the first week: never', () async {
    await begin(-1);
    await RateAsk.maybe(); // the first opening of all
    RateAsk.joy();
    await wait();
    expect(asked, 0);
    expect(AppSettings.I.numOf('rvDays'), 1, reason: 'his first day is counted');
    await begin(6.5, days: 6);
    await RateAsk.maybe();
    RateAsk.joy();
    await wait();
    expect(asked, 0);
  });

  test('a week passed, there on six of its days: after a completed thing, once', () async {
    await begin(7.1, days: 6);
    await RateAsk.maybe();
    expect(asked, 0, reason: 'not at the opening');
    UserStore.I.setPlan(startPage: 1, per: 2);
    UserStore.I.planDone();
    expect(asked, 0, reason: 'a moment is left for his own word');
    await wait();
    expect(asked, 1);
    RateAsk.joy();
    await RateAsk.maybe();
    await wait();
    expect(asked, 1);
  });

  test('one who hardly opens it is not asked; after ten days five days are enough', () async {
    await begin(9, days: 5);
    RateAsk.joy();
    await wait();
    expect(asked, 0);
    await begin(10.1, days: 5);
    RateAsk.joy();
    await wait();
    expect(asked, 1);
    await begin(25, days: 3);
    RateAsk.joy();
    await RateAsk.maybe();
    await wait();
    expect(asked, 0);
  });

  test('there every day and nothing completed: at an opening after ten days', () async {
    await begin(10.1, days: 8);
    await RateAsk.maybe();
    expect(asked, 1);
    await RateAsk.maybe();
    expect(asked, 1);
  });

  test('one who had the app before its days were counted begins with three', () async {
    await begin(40);
    await RateAsk.maybe();
    expect(AppSettings.I.numOf('rvDays'), 4);
    expect(asked, 0);
  });

  test('then after a month, the same way', () async {
    await begin(29.5, step: 1, days: 20);
    RateAsk.joy();
    await RateAsk.maybe();
    await wait();
    expect(asked, 0);
    await begin(30.2, step: 1, days: 20);
    await RateAsk.maybe();
    expect(asked, 0);
    RateAsk.joy();
    await wait();
    expect(asked, 1);
  });

  test('a khatma day and a surah memorized are such things; taking them back is not', () async {
    await begin(8, days: 7);
    UserStore.I.toggleMemorized(112);
    await wait();
    expect(asked, 1);
    await begin(8, days: 7);
    UserStore.I.memorized.add(113);
    UserStore.I.toggleMemorized(113);
    await wait();
    expect(asked, 0);
  });

  test('a child is never asked', () async {
    await begin(12, days: 10);
    RateAsk.child = () => true;
    RateAsk.joy();
    await RateAsk.maybe();
    await wait();
    expect(asked, 0);
  });
}
