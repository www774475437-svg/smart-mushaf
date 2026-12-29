import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اختيارات القارئ: المظهر وحجم الخط.
class Prefs extends ChangeNotifier {
  Prefs._();
  static final I = Prefs._();
  ThemeMode mode = ThemeMode.system;
  double size = 21;
  List<String> searches = [];
  List<int> recent = [];
  late SharedPreferences _p;
  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    mode = ThemeMode.values[(_p.getInt('mode') ?? 0).clamp(0, 2)];
    size = (_p.getDouble('size') ?? 21).clamp(16, 34);
    searches = _p.getStringList('searches') ?? [];
    recent = [for (final x in _p.getStringList('recent') ?? const <String>[]) int.tryParse(x) ?? 0]..remove(0);
  }

  void setMode(ThemeMode m) {
    mode = m;
    _p.setInt('mode', m.index);
    notifyListeners();
  }

  void setSize(double s) {
    size = s.clamp(16, 34);
    _p.setDouble('size', size);
    notifyListeners();
  }

  void searched(String q) {
    searches = [q, ...searches.where((x) => x != q)].take(8).toList();
    _p.setStringList('searches', searches);
  }

  void clearSearches() {
    searches = [];
    _p.remove('searches');
    notifyListeners();
  }

  void read(int id) {
    recent = [id, ...recent.where((x) => x != id)].take(30).toList();
    _p.setStringList('recent', [for (final x in recent) '$x']);
  }
}
