/// عناوين التطبيق، وأرقام الربط بـ Firebase (عامة لا سرّ فيها). الفارغ منها يعني أن الدخول لم يُفعّل بعد.
class AppConfig {
  static const name = 'أجوبة العلماء';
  static const api = String.fromEnvironment('API', defaultValue: 'https://ajwiba.pages.dev');
  static const version = '1.0.0';
  static const buildNumber = int.fromEnvironment('BUILD', defaultValue: 0);
  static const fromPlay = false, owner = '', repo = '', latestReleaseApi = '';
  static const developer = 'أبو عبد الرحمن الأثري', developerLink = 'https://t.me/alhsaar4';

  static const fbKey = String.fromEnvironment('FB_KEY'), fbProject = String.fromEnvironment('FB_PROJECT'), fbSender = String.fromEnvironment('FB_SENDER');
  static const fbIos = String.fromEnvironment('FB_IOS'), fbAndroid = String.fromEnvironment('FB_ANDROID');
  static const googleIos = String.fromEnvironment('GOOGLE_IOS'), googleWeb = String.fromEnvironment('GOOGLE_WEB');

  /// دخول تجريبي للفحص على الجهاز المحلي وحده، لا يقبله الخادم الحقيقي.
  static const testUser = String.fromEnvironment('TEST_USER');
}
