// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/rate_ask.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';

/// When the phone's rating card is asked for: never on the first day, after a completed thing once a day has
/// passed, and on the day after that when nothing was completed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var asked = 0;
  Future<void> begin(double daysAgo, {int step = 0, bool v2 = true}) async {
    asked = 0;
    RateAsk.child = () => false;
    final first = DateTime.now().millisecondsSinceEpoch ~/ 1000 - (daysAgo * 86400).round();
    SharedPreferences.setMockInitialValues({
      if (daysAgo >= 0) 'x_rvFirst': first,
      if (v2) 'x_rvV2': 1,
      'x_rvStep': step,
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

  test('the first day: never', () async {
    await begin(-1);
    await RateAsk.maybe(); // the first opening of all
    RateAsk.joy();
    await wait();
    expect(asked, 0);
    await begin(0.9);
    await RateAsk.maybe();
    RateAsk.joy();
    await wait();
    expect(asked, 0);
  });

  test('a day passed: after a completed thing, once', () async {
    await begin(1.1);
    await RateAsk.maybe(); // opening alone does not ask yet
    expect(asked, 0);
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

  test('nothing completed: the next day, on opening', () async {
    await begin(2.1);
    await RateAsk.maybe();
    expect(asked, 1);
    await RateAsk.maybe();
    expect(asked, 1);
  });

  test('then after two weeks, the same way', () async {
    await begin(13.5, step: 1);
    RateAsk.joy();
    await RateAsk.maybe();
    await wait();
    expect(asked, 0);
    await begin(14.2, step: 1);
    await RateAsk.maybe();
    expect(asked, 0);
    RateAsk.joy();
    await wait();
    expect(asked, 1);
  });

  test('a khatma day and a surah memorized are such things; taking them back is not', () async {
    await begin(1.5);
    UserStore.I.toggleMemorized(112);
    await wait();
    expect(asked, 1);
    await begin(1.5);
    UserStore.I.memorized.add(113);
    UserStore.I.toggleMemorized(113);
    await wait();
    expect(asked, 0);
  });

  test('a child is never asked', () async {
    await begin(5);
    RateAsk.child = () => true;
    RateAsk.joy();
    await RateAsk.maybe();
    await wait();
    expect(asked, 0);
  });
}
