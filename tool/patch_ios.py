"""Prepare the generated iOS project: name, permissions, background audio, icon, team."""
import json, os, pathlib, plistlib, re
from PIL import Image

ios = pathlib.Path('ios')
p = ios / 'Runner/Info.plist'
d = plistlib.loads(p.read_bytes())
d['CFBundleDisplayName'] = 'تبيان القرآن'  # the same name as on the App Store page
d['CFBundleName'] = 'SmartMushaf'
d['CFBundleDevelopmentRegion'] = 'ar'
d['CFBundleLocalizations'] = ['ar', 'en']
d['ITSAppUsesNonExemptEncryption'] = False
d['UIBackgroundModes'] = ['audio']
d['NSMicrophoneUsageDescription'] = 'يُستخدم الميكروفون لتسميع حفظك من القرآن وتصحيح الأخطاء.'
d['NSSpeechRecognitionUsageDescription'] = 'يُستخدم التعرّف على الصوت لمتابعة تلاوتك أثناء التسميع.'
d['NSLocationWhenInUseUsageDescription'] = 'يُستخدم موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSLocationAlwaysAndWhenInUseUsageDescription'] = 'يُستخدم موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSLocationAlwaysUsageDescription'] = 'يُستخدم موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSPhotoLibraryUsageDescription'] = 'تُستخدم صورك حين تختار صورة لحسابك في «درر».'
d['NSPhotoLibraryAddUsageDescription'] = 'يُحفظ في صورك المقطع القرآني الذي تصنعه في «القرآن كروما».'
d['io.flutter.embedded_views_preview'] = True
# Google sign-in: the app's own client, and the address Google returns to
IOS_CLIENT = '1081919849981-bgjho9b8jor9eqdvbsiv6ii0pc7uttjj'
d['GIDClientID'] = IOS_CLIENT + '.apps.googleusercontent.com'
d['CFBundleURLTypes'] = [{'CFBundleTypeRole': 'Editor', 'CFBundleURLSchemes': ['com.googleusercontent.apps.' + IOS_CLIENT]},
                       {'CFBundleTypeRole': 'Editor', 'CFBundleURLSchemes': ['smartmushaf']}]
# on the iPad the app fills the screen and stays upright, like on the phone
d['UIRequiresFullScreen'] = True
d['UISupportedInterfaceOrientations~ipad'] = ['UIInterfaceOrientationPortrait', 'UIInterfaceOrientationPortraitUpsideDown']
# a long press on the icon: four quick doors, with the phone's own symbols
d['UIApplicationShortcutItems'] = [
    {'UIApplicationShortcutItemType': 'page', 'UIApplicationShortcutItemTitle': 'أكمل القراءة', 'UIApplicationShortcutItemIconSymbolName': 'book'},
    {'UIApplicationShortcutItemType': 'pl', 'UIApplicationShortcutItemTitle': 'استمع إلى الصفحة', 'UIApplicationShortcutItemIconSymbolName': 'headphones'},
    {'UIApplicationShortcutItemType': 'ts', 'UIApplicationShortcutItemTitle': 'التسميع', 'UIApplicationShortcutItemIconSymbolName': 'mic'},
    {'UIApplicationShortcutItemType': 'pr', 'UIApplicationShortcutItemTitle': 'أوقات الصلاة', 'UIApplicationShortcutItemIconSymbolName': 'clock'},
]
p.write_bytes(plistlib.dumps(d))

# deployment target (the speech and recognition plugins need a recent iOS)
pod = ios / 'Podfile'
if pod.exists():
    s = pod.read_text()
    s = re.sub(r"#?\s*platform :ios, '[\d.]+'", "platform :ios, '15.0'", s, count=1)
    pod.write_text(s)
pbx = ios / 'Runner.xcodeproj/project.pbxproj'
s = pbx.read_text()
s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;', s)
team = os.environ.get('APPLE_TEAM_ID', '')
if team:
    s = s.replace('PRODUCT_BUNDLE_IDENTIFIER = com.abualathari.smartMushaf;',
                  'PRODUCT_BUNDLE_IDENTIFIER = com.abualathari.smartMushaf;\n\t\t\t\tDEVELOPMENT_TEAM = %s;' % team)
# iPhone and iPad
s = re.sub(r'TARGETED_DEVICE_FAMILY = "[\d,]+";', 'TARGETED_DEVICE_FAMILY = "1,2";', s)
pbx.write_text(s)
fw = ios / 'Flutter/AppFrameworkInfo.plist'
if fw.exists():
    t = fw.read_text()
    t = re.sub(r'(<key>MinimumOSVersion</key>\s*<string>)[0-9.]+(</string>)', r'\g<1>15.0\2', t)
    fw.write_text(t)

# app icon (no transparency allowed by the App Store)
logo = Image.open('assets/images/logo.png').convert('RGB')
big = logo.resize((1024, 1024), Image.LANCZOS)
ic = ios / 'Runner/Assets.xcassets/AppIcon.appiconset'
for e in json.loads((ic / 'Contents.json').read_text())['images']:
    if 'filename' not in e:
        continue
    px = round(float(e['size'].split('x')[0]) * int(e['scale'][0]))
    big.resize((px, px), Image.LANCZOS).save(ic / e['filename'])
print('ios patched', 'team set' if team else 'no team')

# ---------------- extra icons the reader can choose in the settings ----------------
ALT = {'IconStand': 'stand', 'IconSilver': 'silverm', 'IconVelvet': 'velvet', 'IconMaroon': 'maroon', 'IconTeal': 'teal', 'IconGold': 'gold', 'IconFlatGreen': 'flatgreen', 'IconBlack': 'black', 'IconNavy': 'navy', 'IconClassic': 'classic'}
xc = ios / 'Runner/Assets.xcassets'
for name, src in ALT.items():
    d = xc / f'{name}.appiconset'
    d.mkdir(parents=True, exist_ok=True)
    Image.open(f'tool/icons/{src}.jpg').convert('RGB').resize((1024, 1024), Image.LANCZOS).save(d / 'icon.png', optimize=True)
    (d / 'Contents.json').write_text(json.dumps({
        'images': [{'filename': 'icon.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}],
        'info': {'author': 'xcode', 'version': 1}}))
s = pbx.read_text()
n_before = s.count('ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;')
assert n_before >= 1, 'no app icon setting in the project'
if 'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES' not in s:
    s = s.replace('ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;',
                  'ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n\t\t\t\tASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "%s";'
                  '\n\t\t\t\tASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS = YES;' % ' '.join(ALT))
    pbx.write_text(s)

# the channel the app uses to switch the icon
ad = ios / 'Runner/AppDelegate.swift'
a = ad.read_text()
if 'AppIconChannel' not in a:
    m = re.search(r'GeneratedPluginRegistrant\.register\(with: ([^)]+)\)', a)
    assert m, 'AppDelegate has no plugin registration'
    reg = m.group(1)
    a = a.replace(m.group(0), m.group(0) + '\n    if let r = %s.registrar(forPlugin: "AppIconChannel") { AppIconChannel.register(with: r) }' % reg, 1)
    if 'import AVFoundation' not in a:
        a = 'import AVFoundation\n' + a
    a += '''

class AppIconChannel: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "tibyan/icon", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AppIconChannel(), channel: ch)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "supported":
      result(UIApplication.shared.supportsAlternateIcons)
    case "get":
      result(UIApplication.shared.alternateIconName ?? "")
    case "car":
      // true only for a car's own audio (CarPlay); earphones and speakers are other kinds of port
      let outs = AVAudioSession.sharedInstance().currentRoute.outputs
      result(outs.contains { $0.portType == .carAudio })
    case "set":
      let n = call.arguments as? String ?? ""
      UIApplication.shared.setAlternateIconName(n.isEmpty ? nil : n) { err in
        DispatchQueue.main.async { result(err == nil) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
'''
    ad.write_text(a)
print('ios icons ready:', ', '.join(ALT))


# ---------------- the Apple Watch: the phone sends it the times and obeys its buttons ----------------
a = ad.read_text()
if 'WatchChannel' not in a:
    m = re.search(r'GeneratedPluginRegistrant\.register\(with: ([^)]+)\)', a)
    reg = m.group(1)
    a = a.replace(m.group(0), m.group(0) + '\n    if let r = %s.registrar(forPlugin: "WatchChannel") { WatchChannel.register(with: r) }' % reg, 1)
    if 'import WatchConnectivity' not in a:
        a = 'import WatchConnectivity\n' + a
    a += """

class WatchChannel: NSObject, FlutterPlugin, WCSessionDelegate {
  static var ch: FlutterMethodChannel?
  static let me = WatchChannel()

  static func register(with registrar: FlutterPluginRegistrar) {
    let c = FlutterMethodChannel(name: "tibyan/watch", binaryMessenger: registrar.messenger())
    ch = c
    registrar.addMethodCallDelegate(me, channel: c)
    if WCSession.isSupported() {
      WCSession.default.delegate = me
      WCSession.default.activate()
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "update", let m = call.arguments as? [String: Any] else {
      result(FlutterMethodNotImplemented)
      return
    }
    if WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired, WCSession.default.isWatchAppInstalled {
      try? WCSession.default.updateApplicationContext(m)
    }
    result(true)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    guard let cmd = message["cmd"] as? String else { return }
    DispatchQueue.main.async { WatchChannel.ch?.invokeMethod("cmd", arguments: cmd) }
  }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
  func sessionDidBecomeInactive(_ session: WCSession) {}
  func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
}
"""
    ad.write_text(a)
print('watch channel ready')

# the first thing seen when the app opens, and its card among the open apps: the app's gold mushaf in
# the middle of the white page (the same mark and size the app then shows itself)
try:
    li = ios / 'Runner/Assets.xcassets/LaunchImage.imageset'
    if li.is_dir():
        book = Image.open('assets/images/book.png').convert('RGBA')
        for n, px in (('LaunchImage.png', 178), ('LaunchImage@2x.png', 356), ('LaunchImage@3x.png', 534)):
            book.resize((px, px), Image.LANCZOS).save(li / n)
        print('launch image set')
except Exception as e:  # noqa
    print('launch image not set:', e)
