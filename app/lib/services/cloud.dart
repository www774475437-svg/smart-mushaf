import 'package:flutter/foundation.dart';

/// قرّاء المصحف كما هم في التطبيق، لا يعدّلهم أحد من هنا.
class Cloud extends ChangeNotifier {
  Cloud._();
  static final instance = Cloud._();
  final bool ready = false, isFullAdmin = false;
  final Map reciters = const {};
  Future<String?> setConfig(String id, Map<String, dynamic> data, String what) async => null;
}
