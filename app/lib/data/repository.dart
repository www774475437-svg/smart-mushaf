import 'package:flutter/foundation.dart';

String normalizeArabic(String s) => s
    .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .toLowerCase();

/// ما تحتاجه صفحات المصحف من إعدادات التطبيق.
class Repository extends ChangeNotifier {
  Repository._();
  static final instance = Repository._();
  String palette = 'teal';
}
