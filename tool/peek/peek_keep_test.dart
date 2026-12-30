import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/store.dart';

/// What a reader memorised is not lost: every part comes back after the app is closed; a part that cannot be read
/// does not take the others with it, and is taken from the copy of the day before.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  test('the progress is kept', () async {
    SharedPreferences.setMockInitialValues({});
    final u = UserStore.I;
    await u.init();
    final p = await SharedPreferences.getInstance();
    u.memorized = {1, 78, 112};
    u.pageStatus = {604: 1, 603: 2};
    u.notes = {5: 'ملاحظة'};
    u.reviewed(112, true);
    u.setPlan(startPage: 582, per: 2);
    u.setLastPage(585);
    final raw = p.getString('userStore')!;

    // closed and opened again
    void wipe() {
      u.memorized = {};
      u.pageStatus = {};
      u.notes = {};
      u.review = {};
      u.planPer = 0;
      u.planPos = 0;
      u.mistakes = [];
    }

    void whole() {
      expect(u.memorized, {1, 78, 112});
      expect(u.pageStatus, {604: 1, 603: 2});
      expect(u.notes, {5: 'ملاحظة'});
      expect(u.review.keys, [112]);
      expect(u.planPer, 2);
      expect(u.lastPage, 585);
    }

    wipe();
    await u.init();
    whole();
    expect(p.getString('userStoreOld'), raw, reason: 'a copy is put by');

    // one part is spoiled: the rest is read, and that part comes from the copy
    final m = jsonDecode(raw) as Map<String, dynamic>;
    m['b'] = [
      {'x': 1}
    ];
    m['ps'] = {'not a page': 1};
    await p.setString('userStore', jsonEncode(m));
    wipe();
    await u.init();
    whole();
    expect(p.getString('userStoreBad'), isNotNull, reason: 'the paper itself is kept aside');

    // the whole paper cut short (the phone went off while it was written)
    await p.setString('userStore', raw.substring(0, raw.length ~/ 2));
    wipe();
    await u.init();
    whole();

    // and what is saved after that is whole again
    u.reviewed(1, true);
    wipe();
    await u.init();
    expect(u.memorized, {1, 78, 112});
    expect(u.review.keys.toSet(), {112, 1});
  });
}
