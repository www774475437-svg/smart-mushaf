import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/settings.dart';
import 'quran.dart';

dynamic _decodeTopics(Uint8List b) => jsonDecode(utf8.decode(GZipDecoder().decodeBytes(b)));

/// The seven families of subjects, each with a calm colour of ours.
const List<Color> kTopicColors = [
  Color(0xFF86B8E8), // آيات الله وقدرته ونعمه والعقيدة
  Color(0xFF93CB85), // المؤمنون والجنة والجهاد
  Color(0xFFEA9C9C), // الكافرون وجهنم والقيامة
  Color(0xFFE9CC62), // النبي ﷺ والأنبياء والأمم السابقة
  Color(0xFFBDA0E6), // آيات الأحكام
  Color(0xFFEFAE78), // القرآن الكريم
  Color(0xFFC4B8A4), // ضرب الأمثال
];

/// «المصحف الموضوعي»: every ayah under one of seven families of subjects.
/// The division is that of «التفسير الموضوعي للحافظ المتقن» (دار غار حراء، دمشق).
class Topics {
  Topics._();
  static final Topics I = Topics._();
  bool ready = false;
  Future<void>? _f;
  List<String> families = const [];
  List<List<String>> categories = const [];
  Map<String, dynamic> source = const {};

  /// The family of each ayah (by its place in the whole mushaf), and its subject.
  Uint8List _fam = Uint8List(0);
  final List<String> _topicOf = [];

  Future<void> load() => _f ??= _load();

  Future<void> _load() async {
    try {
      final d = await rootBundle.load('assets/gharib/topics.json.gz');
      final m = await compute(_decodeTopics, d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes)) as Map<String, dynamic>;
      families = (m['f'] as List).cast<String>();
      categories = [for (final c in m['c'] as List) (c as List).cast<String>()];
      source = (m['src'] as Map).cast<String, dynamic>();
      final q = QuranData.I;
      final n = q.ayahs.length;
      final fam = Uint8List(n)..fillRange(0, n, 255);
      final top = List<String>.filled(n, '');
      final surahs = m['s'] as List;
      for (var s = 1; s <= surahs.length; s++) {
        for (final r in surahs[s - 1] as List) {
          final row = r as List;
          final ay = row.length > 4 ? (row[4] as List).cast<int>() : [for (var a = row[0] as int; a <= (row[1] as int); a++) a];
          for (final a in ay) {
            final g = q.gOf(s, a);
            if (g < 0 || g >= n) continue;
            fam[g] = row[2] as int;
            top[g] = row[3] as String;
          }
        }
      }
      _fam = fam;
      _topicOf
        ..clear()
        ..addAll(top);
      ready = true;
      // the pages already on screen take their colours
      AppSettings.I.touch();
    } catch (_) {}
  }

  /// The passages whose subject holds what is searched: from which ayah to which, and the subject.
  List<(int, int, String)> find(String query, {int limit = 200}) {
    final n = normalizeAr(query);
    final out = <(int, int, String)>[];
    if (!ready || n.length < 2) return out;
    final q = QuranData.I;
    for (var g = 0; g < _topicOf.length;) {
      var e = g;
      while (e + 1 < _topicOf.length && _topicOf[e + 1] == _topicOf[g] && q.ayahs[e + 1].s == q.ayahs[g].s) {
        e++;
      }
      if (_topicOf[g].isNotEmpty && normalizeAr(_topicOf[g]).contains(n)) {
        out.add((g, e, _topicOf[g]));
        if (out.length >= limit) break;
      }
      g = e + 1;
    }
    return out;
  }

  int? familyOf(int g) => (!ready || g < 0 || g >= _fam.length || _fam[g] == 255) ? null : _fam[g];
  String topicOf(int g) => (!ready || g < 0 || g >= _topicOf.length) ? '' : _topicOf[g];
}
