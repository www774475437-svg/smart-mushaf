"""Prepare the generated iOS project: name, permissions, background audio, icon, team."""
import json, os, pathlib, plistlib, re
from PIL import Image

ios = pathlib.Path('ios')
p = ios / 'Runner/Info.plist'
d = plistlib.loads(p.read_bytes())
d['CFBundleDisplayName'] = 'تبيان القرآن'  # the same name as on the App Store page
d['CFBundleName'] = 'SmartMushaf'
# a phone in neither Arabic nor English gets the English name and words of the system (see add_targets.rb)
d['CFBundleDevelopmentRegion'] = 'en'
d['CFBundleLocalizations'] = ['ar', 'en']
d['ITSAppUsesNonExemptEncryption'] = False
d['UIBackgroundModes'] = ['audio']
d['NSMicrophoneUsageDescription'] = 'يُستخدم الميكروفون لتسميع حفظك من القرآن وتصحيح الأخطاء.'
d['NSCameraUsageDescription'] = 'تُستخدم الكاميرا لقراءة الرمز المطبوع على شهادات «المجلس» للتحقق منها.'
d['NSSpeechRecognitionUsageDescription'] = 'يُستخدم التعرّف على الصوت لمتابعة تلاوتك أثناء التسميع.'
d['NSLocationWhenInUseUsageDescription'] = 'يُستخدم موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSLocationAlwaysAndWhenInUseUsageDescription'] = 'يُستخدم موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSLocationAlwaysUsageDescription'] = 'يُستخدم موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSPhotoLibraryUsageDescription'] = 'تُستخدم صورك حين تختار صورة لحسابك في «درر».'
d['NSPhotoLibraryAddUsageDescription'] = 'يُحفظ في صورك المقطع القرآني الذي تصنعه في التطبيق.'
d['NSMotionUsageDescription'] = 'تُستخدم حركة الهاتف لتفتح لك صفحة الإبلاغ عن خطأ حين تهزّه.'
# Siri knows the app by its short name too
d['INAlternativeAppNames'] = [{'INAlternativeAppName': n} for n in ('تبيان', 'Tibyan')]
d['io.flutter.embedded_views_preview'] = True
# Google sign-in: the app's own client, and the address Google returns to
IOS_CLIENT = '1081919849981-bgjho9b8jor9eqdvbsiv6ii0pc7uttjj'
d['GIDClientID'] = IOS_CLIENT + '.apps.googleusercontent.com'
d['CFBundleURLTypes'] = [{'CFBundleTypeRole': 'Editor', 'CFBundleURLSchemes': ['com.googleusercontent.apps.' + IOS_CLIENT]},
                       {'CFBundleTypeRole': 'Editor', 'CFBundleURLSchemes': ['smartmushaf']}]
# on the iPad the app fills the screen and stays upright, like on the phone
d['UIRequiresFullScreen'] = True
# the phone: upright, and on its side for the whole screen of «المشاهدة» (the same as Flutter's own list)
d['UISupportedInterfaceOrientations'] = ['UIInterfaceOrientationPortrait', 'UIInterfaceOrientationLandscapeLeft', 'UIInterfaceOrientationLandscapeRight']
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
        a = 'import WatchConnectivity\nimport WidgetKit\n' + a
    a += """

class WatchChannel: NSObject, FlutterPlugin, WCSessionDelegate {
  static var ch: FlutterMethodChannel?
  static let q = DispatchQueue(label: "tibyan.watch", qos: .utility)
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
    guard let m = call.arguments as? [String: Any], call.method == "update" || call.method == "cards" else {
      result(FlutterMethodNotImplemented)
      return
    }
    // off the screen's thread: these wait on other parts of the system, and a page being turned must not wait with them
    let cards = call.method == "cards"
    WatchChannel.q.async {
      if cards {
        if let d = UserDefaults(suiteName: "group.com.abualathari.smartMushaf") {
          for (k, v) in m { d.set(v, forKey: k) }
          WidgetCenter.shared.reloadAllTimelines()
        }
      } else if WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired, WCSession.default.isWatchAppInstalled {
        try? WCSession.default.updateApplicationContext(m)
      }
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

# ---------------- mosques near the reader, from Apple's own maps (MapKit local search) ----------------
a = ad.read_text()
if 'MosqueSearchChannel' not in a:
    m = re.search(r'GeneratedPluginRegistrant\.register\(with: ([^)]+)\)', a)
    reg = m.group(1)
    a = a.replace(m.group(0), m.group(0) + '\n    if let r = %s.registrar(forPlugin: "MosqueSearchChannel") { MosqueSearchChannel.register(with: r) }' % reg, 1)
    if 'import MapKit' not in a:
        a = 'import MapKit\n' + a
    if 'import Security' not in a:
        a = 'import Security\n' + a
    a += """

class MosqueSearchChannel: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let c = FlutterMethodChannel(name: "tibyan/mosques", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(MosqueSearchChannel(), channel: c)
  }

  // the way from a place to a mosque, on foot or by car, from Apple's own maps
  private func route(_ m: [String: Any], _ result: @escaping FlutterResult) {
    guard let a = m["lat"] as? Double, let b = m["lng"] as? Double, let c = m["toLat"] as? Double, let d = m["toLng"] as? Double else {
      result(nil)
      return
    }
    let r = MKDirections.Request()
    r.source = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: a, longitude: b)))
    r.destination = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: c, longitude: d)))
    r.transportType = (m["walk"] as? Bool ?? false) ? .walking : .automobile
    MKDirections(request: r).calculate { resp, _ in
      guard let way = resp?.routes.first else {
        DispatchQueue.main.async { result(nil) }
        return
      }
      var at = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: way.polyline.pointCount)
      way.polyline.getCoordinates(&at, range: NSRange(location: 0, length: way.polyline.pointCount))
      var flat: [Double] = []
      for p in at { flat.append(p.latitude); flat.append(p.longitude) }
      let steps: [[String: Any]] = way.steps.filter { !$0.instructions.isEmpty }.map { ["t": $0.instructions, "m": $0.distance] }
      DispatchQueue.main.async { result(["m": way.distance, "s": way.expectedTravelTime, "at": flat, "steps": steps]) }
    }
  }

  // a mark of this phone kept in the keychain: it stays when the app is deleted and installed again
  private func mark() -> String {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "tibyan.mark", kSecAttrAccount as String: "m"]
    var read = q
    read[kSecReturnData as String] = true
    read[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: AnyObject?
    if SecItemCopyMatching(read as CFDictionary, &out) == errSecSuccess, let d = out as? Data, let s = String(data: d, encoding: .utf8), !s.isEmpty {
      return s
    }
    let s = UUID().uuidString.lowercased()
    var add = q
    add[kSecValueData as String] = Data(s.utf8)
    add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
    SecItemAdd(add as CFDictionary, nil)
    return s
  }

  // the half minute the system grants an app that was left, so an answer on its way arrives
  private var held: UIBackgroundTaskIdentifier = .invalid
  private func letGo() {
    if held != .invalid {
      UIApplication.shared.endBackgroundTask(held)
      held = .invalid
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "hold" {
      letGo()
      held = UIApplication.shared.beginBackgroundTask(withName: "ask") { [weak self] in self?.letGo() }
      result(nil)
      return
    }
    if call.method == "release" {
      letGo()
      result(nil)
      return
    }
    if call.method == "mark" {
      result(mark())
      return
    }
    if call.method == "device" {
      // the kind of phone and its system, for the report of a fault (no name of the reader's, no mark of the phone)
      var u = utsname()
      uname(&u)
      let m = withUnsafePointer(to: &u.machine) { $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) } }
      result(m + " • iOS " + UIDevice.current.systemVersion)
      return
    }
    if call.method == "free" {
      // how much room is left on the phone for what the reader asks to keep, in bytes (-1: not known)
      var n: Int64 = -1
      if let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
         let c = v.volumeAvailableCapacityForImportantUsage {
        n = c
      }
      result(NSNumber(value: n))
      return
    }
    if call.method == "route", let m = call.arguments as? [String: Any] {
      route(m, result)
      return
    }
    guard call.method == "near", let m = call.arguments as? [String: Any],
          let lat = m["lat"] as? Double, let lng = m["lng"] as? Double else {
      result(FlutterMethodNotImplemented)
      return
    }
    let radius = (m["radius"] as? Double) ?? 8000
    let center = CLLocationCoordinate2D(latitude: lat, longitude: lng)
    let region = MKCoordinateRegion(center: center, latitudinalMeters: radius * 2, longitudinalMeters: radius * 2)
    var found: [String: [String: Any]] = [:]
    let group = DispatchGroup()
    func take(_ items: [MKMapItem]) {
      for it in items {
        let c = it.placemark.coordinate
        let key = String(format: "%.4f,%.4f", c.latitude, c.longitude)
        found[key] = ["name": it.name ?? "", "lat": c.latitude, "lng": c.longitude]
      }
    }
    // by the word, in Arabic and English, so none is missed
    for q in ["mosque", "مسجد", "masjid", "islamic center"] {
      let r = MKLocalSearch.Request()
      r.naturalLanguageQuery = q
      r.region = region
      group.enter()
      MKLocalSearch(request: r).start { resp, _ in
        DispatchQueue.main.async { take(resp?.mapItems ?? []); group.leave() }
      }
    }
    group.notify(queue: .main) { result(Array(found.values)) }
  }
}
"""
    ad.write_text(a)
print('mosque search ready')

# ---------------- what is asked of the app by voice (Siri and Shortcuts) ----------------
a = ad.read_text()
if 'SayChannel' not in a:
    m = re.search(r'GeneratedPluginRegistrant\.register\(with: ([^)]+)\)', a)
    reg = m.group(1)
    a = a.replace(m.group(0), m.group(0) + '\n    if let r = %s.registrar(forPlugin: "SayChannel") { SayChannel.register(with: r) }' % reg, 1)
    if 'import AppIntents' not in a:
        a = 'import AppIntents\n' + a
    names = [re.findall(r"'([^']+)'", pathlib.Path(f).read_text(encoding='utf-8').split('= [')[1].split('];')[0]) for f in ('lib/data/surah_names.dart', 'lib/data/surah_en.dart')]
    assert all(len(n) == 114 for n in names), 'the surahs are not 114'
    sw = pathlib.Path('tool/ios_ext/Say.swift').read_text(encoding='utf-8')
    for k, n in zip(('__AR__', '__EN__'), names):
        sw = sw.replace(k, ', '.join('"%s"' % x for x in n))
    ad.write_text(a + sw)
print('voice ready')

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


# ---------------- picture in picture: «المشاهدة» in the phone's own floating window, like a video ----------------
# The window is drawn here on the phone itself (the background, moving if it is a moving scene, and the ayah
# over it), so it keeps going over other apps and when the app is away, where Flutter cannot draw.
a = ad.read_text()
if 'PipChannel' not in a:
    m = re.search(r'GeneratedPluginRegistrant\.register\(with: ([^)]+)\)', a)
    reg = m.group(1)
    a = a.replace(m.group(0), m.group(0) + '\n    if let r = %s.registrar(forPlugin: "PipChannel") { PipChannel.register(with: r) }' % reg, 1)
    for imp in ('import AVKit', 'import AVFoundation', 'import CoreText'):
        if imp not in a:
            a = imp + '\n' + a
    a += r'''

class PipChannel: NSObject, FlutterPlugin, AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
  static let me = PipChannel()
  static var ch: FlutterMethodChannel?
  static var fontsDir = ""

  let W = 960, H = 540
  var layer: AVSampleBufferDisplayLayer?
  var host: UIView?
  var ctl: AVPictureInPictureController?
  var timer: DispatchSourceTimer?
  let q = DispatchQueue(label: "tibyan.pip")

  // what is drawn
  var frames: [CGImage] = []
  var frameAt = 0
  var still: CGImage?
  var grad: [UIColor] = [UIColor(red: 0.06, green: 0.10, blue: 0.08, alpha: 1), UIColor(red: 0.02, green: 0.03, blue: 0.03, alpha: 1)]
  var light = false
  var textImg: CGImage?
  var textKey = ""
  var paused = false
  var bgKey = ""
  var quranFont = "KFGQPC HAFS Uthmanic Script"
  var pipOn = false
  var idle = 0
  var asleep: NSKeyValueObservation?
  var leftAt: Double = -100
  var stoppedAt: Double = 0
  // the stage's own picture of the ayah, drawn by the app: when there is one, it is shown as it is
  var overPath = ""
  var overImg: CGImage?

  static func register(with registrar: FlutterPluginRegistrar) {
    let c = FlutterMethodChannel(name: "tibyan/pip", binaryMessenger: registrar.messenger())
    ch = c
    registrar.addMethodCallDelegate(me, channel: c)
    me.loadFont(registrar.lookupKey(forAsset: "assets/fonts/UthmanicHafs.ttf"))
  }

  func loadFont(_ key: String) {
    let path = Bundle.main.path(forResource: key, ofType: nil) ?? (Bundle.main.bundlePath + "/Frameworks/App.framework/flutter_assets/assets/fonts/UthmanicHafs.ttf")
    let url = URL(fileURLWithPath: path)
    if let prov = CGDataProvider(url: url as CFURL), let f = CGFont(prov), let n = f.postScriptName as String? {
      var err: Unmanaged<CFError>?
      CTFontManagerRegisterGraphicsFont(f, &err)
      quranFont = n
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let m = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "supported":
      if #available(iOS 15.0, *) { result(AVPictureInPictureController.isPictureInPictureSupported()) } else { result(false) }
    case "update":
      update(m)
      result(true)
    case "arm":
      // ready to open by itself when the app is left
      prepare()
      if #available(iOS 15.0, *) { ctl?.canStartPictureInPictureAutomaticallyFromInline = (m["on"] as? Bool) ?? false }
      result(true)
    case "start":
      prepare()
      startWhenPossible(tries: 15)
      result(true)
    case "stop":
      ctl?.stopPictureInPicture()
      if #available(iOS 15.0, *) { ctl?.canStartPictureInPictureAutomaticallyFromInline = false }
      result(true)
    case "active":
      result(ctl?.isPictureInPictureActive ?? false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func prepare() {
    guard #available(iOS 15.0, *), layer == nil else { return }
    guard let win = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.windows.first { $0.isKeyWindow } }).first
            ?? UIApplication.shared.windows.first, let root = win.rootViewController?.view else { return }
    // the source of the floating window: two points wide, in the very corner of the screen under its round
    // edge, so it is never seen in the app (the phone's own floating window takes its size from the pictures)
    let v = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
    v.isUserInteractionEnabled = false
    v.clipsToBounds = true
    let l = AVSampleBufferDisplayLayer()
    l.frame = v.bounds
    l.videoGravity = .resizeAspect
    v.layer.addSublayer(l)
    root.addSubview(v)
    _ = win
    host = v
    layer = l
    let src = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: l, playbackDelegate: self)
    let c = AVPictureInPictureController(contentSource: src)
    c.delegate = self
    c.requiresLinearPlayback = true
    ctl = c
    // the moment the app is left, and the moment the phone puts the window to sleep (its screen was locked)
    NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
      self?.leftAt = CACurrentMediaTime()
    }
    asleep = c.observe(\.isPictureInPictureSuspended, options: [.new]) { [weak self] c, _ in
      DispatchQueue.main.async {
        guard let me = self, c.isPictureInPictureSuspended, me.stoppedAt > 0, CACurrentMediaTime() - me.stoppedAt < 4 else { return }
        me.goOn()
      }
    }
    run()
  }

  func run() {
    timer?.cancel()
    let t = DispatchSource.makeTimerSource(queue: q)
    t.schedule(deadline: .now(), repeating: .milliseconds(66))
    t.setEventHandler { [weak self] in self?.tick() }
    t.resume()
    timer = t
  }

  func startWhenPossible(tries: Int) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
      guard let c = self.ctl else { return }
      if c.isPictureInPicturePossible { c.startPictureInPicture() } else if tries > 0 { self.startWhenPossible(tries: tries - 1) }
    }
  }

  // ---- what the Dart side tells: the picture behind, the ayah and the names
  func update(_ m: [String: Any]) {
    let ayah = m["ayah"] as? String ?? ""
    let title = m["title"] as? String ?? ""
    let foot = m["foot"] as? String ?? ""
    let isLight = m["light"] as? Bool ?? false
    let p = m["paused"] as? Bool ?? false
    let bg = m["bg"] as? String ?? ""
    let url = m["url"] as? String ?? ""
    let cols = m["grad"] as? [Int] ?? []
    let over = m["over"] as? String ?? ""
    q.async {
      if over != self.overPath {
        self.overPath = over
        // decoded once into a plain picture, so each frame only lays it on
        self.overImg = over.isEmpty ? nil : self.scaled(UIImage(contentsOfFile: over)?.cgImage)
      }
      self.paused = p
      self.light = isLight
      if cols.count == 2 { self.grad = cols.map { PipChannel.color($0) } }
      let k = "\(ayah)|\(title)|\(foot)|\(isLight)"
      if k != self.textKey {
        self.textKey = k
        self.textImg = self.drawText(ayah: ayah, title: title, foot: foot)
      }
      let bk = bg + "|" + url
      if bk != self.bgKey {
        self.bgKey = bk
        self.loadBg(path: bg, url: url)
      }
    }
    DispatchQueue.main.async {
      if #available(iOS 15.0, *) { self.ctl?.invalidatePlaybackState() }
    }
  }

  static func color(_ v: Int) -> UIColor {
    UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
  }

  func loadBg(path: String, url: String) {
    frames = []
    frameAt = 0
    still = nil
    if !path.isEmpty, FileManager.default.fileExists(atPath: path) {
      if path.hasSuffix(".mp4") { readFilm(URL(fileURLWithPath: path)) } else { still = scaled(UIImage(contentsOfFile: path)?.cgImage) }
      return
    }
    guard !url.isEmpty, let u = URL(string: url) else { return }
    URLSession.shared.dataTask(with: u) { data, _, _ in
      guard let data = data else { return }
      self.q.async {
        if url.hasSuffix(".mp4") {
          let f = URL(fileURLWithPath: NSTemporaryDirectory() + "pip_bg.mp4")
          try? data.write(to: f)
          self.readFilm(f)
        } else {
          self.still = self.scaled(UIImage(data: data)?.cgImage)
        }
      }
    }.resume()
  }

  // a short moving scene, read once into small pictures and shown again and again
  func readFilm(_ u: URL) {
    let asset = AVURLAsset(url: u)
    guard let track = asset.tracks(withMediaType: .video).first, let r = try? AVAssetReader(asset: asset) else { return }
    let out = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    r.add(out)
    r.startReading()
    var list: [CGImage] = []
    var i = 0
    let ci = CIContext()
    while let sb = out.copyNextSampleBuffer() {
      defer { i += 1 }
      if i % 2 != 0 { continue }  // fifteen pictures a second are enough
      guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
      let img = CIImage(cvPixelBuffer: pb)
      let s = CGFloat(W) / img.extent.width
      if let cg = ci.createCGImage(img.transformed(by: CGAffineTransform(scaleX: s, y: s)), from: CGRect(x: 0, y: 0, width: CGFloat(W), height: img.extent.height * s)) {
        list.append(cg)
      }
      if list.count >= 140 { break }
    }
    frames = list
  }

  func scaled(_ cg: CGImage?) -> CGImage? {
    guard let cg = cg else { return nil }
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)
    // fill the frame, cut at the edges like a video
    let sw = CGFloat(W) / CGFloat(cg.width), sh = CGFloat(H) / CGFloat(cg.height)
    let s = max(sw, sh)
    let w = CGFloat(cg.width) * s, h = CGFloat(cg.height) * s
    ctx?.interpolationQuality = .high
    ctx?.draw(cg, in: CGRect(x: (CGFloat(W) - w) / 2, y: (CGFloat(H) - h) / 2, width: w, height: h))
    return ctx?.makeImage()
  }

  func drawText(ayah: String, title: String, foot: String) -> CGImage? {
    let size = CGSize(width: W, height: H)
    let ink = light ? UIColor(red: 0.11, green: 0.09, blue: 0.06, alpha: 1) : UIColor.white
    let soft = ink.withAlphaComponent(0.75)
    let fmt = UIGraphicsImageRendererFormat()
    fmt.scale = 1
    fmt.opaque = false
    let img = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
      let para = NSMutableParagraphStyle()
      para.alignment = .center
      para.baseWritingDirection = .rightToLeft
      para.lineBreakMode = .byWordWrapping
      // the surah's name at the top, the reciter and page at the foot
      let small = UIFont.systemFont(ofSize: 26, weight: .semibold)
      (title as NSString).draw(in: CGRect(x: 40, y: 22, width: CGFloat(W) - 80, height: 40), withAttributes: [.font: small, .foregroundColor: soft, .paragraphStyle: para])
      (foot as NSString).draw(in: CGRect(x: 40, y: CGFloat(H) - 58, width: CGFloat(W) - 80, height: 40), withAttributes: [.font: UIFont.systemFont(ofSize: 22, weight: .medium), .foregroundColor: soft, .paragraphStyle: para])
      // the ayah as large as it can be in the middle
      let box = CGRect(x: 50, y: 74, width: CGFloat(W) - 100, height: CGFloat(H) - 150)
      var fs: CGFloat = 64
      var attr: [NSAttributedString.Key: Any] = [:]
      var r = CGRect.zero
      while fs >= 22 {
        let f = UIFont(name: quranFont, size: fs) ?? UIFont.systemFont(ofSize: fs)
        let shadow = NSShadow()
        shadow.shadowColor = (light ? UIColor.white : UIColor.black).withAlphaComponent(0.55)
        shadow.shadowBlurRadius = 8
        attr = [.font: f, .foregroundColor: ink, .paragraphStyle: para, .shadow: shadow]
        r = (ayah as NSString).boundingRect(with: CGSize(width: box.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], attributes: attr, context: nil)
        if r.height <= box.height { break }
        fs -= 4
      }
      let y = box.minY + max(0, (box.height - r.height) / 2)
      (ayah as NSString).draw(with: CGRect(x: box.minX, y: y, width: box.width, height: box.height - (y - box.minY)), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attr, context: nil)
    }
    return img.cgImage
  }

  // one picture of the window: the background, a soft veil, the writing
  func tick() {
    guard let l = layer else { return }
    // only ready and waiting: a picture now and then is enough
    if !pipOn {
      idle += 1
      if idle % 8 != 1 { return }
    }
    var pb: CVPixelBuffer?
    let attrs = [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
    CVPixelBufferCreate(kCFAllocatorDefault, W, H, kCVPixelFormatType_32BGRA, attrs, &pb)
    guard let buf = pb else { return }
    CVPixelBufferLockBaseAddress(buf, [])
    if let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
      let full = CGRect(x: 0, y: 0, width: W, height: H)
      if !frames.isEmpty {
        ctx.draw(frames[frameAt % frames.count], in: full)
        if !paused { frameAt += 1 }
      } else if let s = still {
        ctx.draw(s, in: full)
      } else {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: grad.map { $0.cgColor } as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: CGFloat(H)), end: CGPoint(x: CGFloat(W), y: 0), options: [])
      }
      if let o = overImg {
        // the app's own drawing of the stage: its shade, letters and colours, over the moving background
        ctx.interpolationQuality = .high
        ctx.draw(o, in: full)
      } else {
        if frames.isEmpty == false || still != nil {
          ctx.setFillColor((light ? UIColor.white : UIColor.black).withAlphaComponent(0.36).cgColor)
          ctx.fill(full)
        }
        if let t = textImg { ctx.draw(t, in: full) }
      }
    }
    CVPixelBufferUnlockBaseAddress(buf, [])

    var fmt: CMVideoFormatDescription?
    CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buf, formatDescriptionOut: &fmt)
    guard let f = fmt else { return }
    var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 15), presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid)
    var sb: CMSampleBuffer?
    CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buf, formatDescription: f, sampleTiming: &timing, sampleBufferOut: &sb)
    guard let s = sb else { return }
    if let arr = CMSampleBufferGetSampleAttachmentsArray(s, createIfNecessary: true) as? [NSMutableDictionary], let d = arr.first {
      d[kCMSampleAttachmentKey_DisplayImmediately] = true
    }
    DispatchQueue.main.async {
      if l.status == .failed { l.flush() }
      if l.isReadyForMoreMediaData { l.enqueue(s) }
    }
  }

  // ---- the buttons of the phone's window
  func pictureInPictureController(_ c: AVPictureInPictureController, setPlaying playing: Bool) {
    if playing {
      stoppedAt = 0
      paused = false
      PipChannel.ch?.invokeMethod("toggle", arguments: true)
      return
    }
    // When the screen is locked the phone itself asks the window to stop, as it does with a film. A recitation goes
    // on behind a locked screen: only the reader's own press on the window's button stops it.
    if !c.isPictureInPictureActive || c.isPictureInPictureSuspended || CACurrentMediaTime() - leftAt < 2.5 {
      goOn()
      return
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
      if c.isPictureInPictureSuspended {
        self.goOn()
      } else {
        self.stoppedAt = CACurrentMediaTime()
        self.paused = true
        PipChannel.ch?.invokeMethod("toggle", arguments: false)
      }
    }
  }
  /// The recitation is not stopped (and if it was a moment ago, it is taken up again), and the window is told so.
  func goOn() {
    let was = stoppedAt > 0
    if paused && !was { return }  // the reader himself had stopped it before
    stoppedAt = 0
    paused = false
    if was { PipChannel.ch?.invokeMethod("toggle", arguments: true) }
    if #available(iOS 15.0, *) { ctl?.invalidatePlaybackState() }
  }
  func pictureInPictureControllerTimeRangeForPlayback(_ c: AVPictureInPictureController) -> CMTimeRange {
    CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
  }
  func pictureInPictureControllerIsPlaybackPaused(_ c: AVPictureInPictureController) -> Bool { paused }
  func pictureInPictureController(_ c: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
  func pictureInPictureController(_ c: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion completionHandler: @escaping () -> Void) {
    PipChannel.ch?.invokeMethod("skip", arguments: CMTimeGetSeconds(skipInterval))
    completionHandler()
  }

  // the button that brings it back into the app: the app opens «المشاهدة» where it was
  func pictureInPictureController(_ c: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
    PipChannel.ch?.invokeMethod("restore", arguments: nil)
    completionHandler(true)
  }
  func pictureInPictureControllerWillStartPictureInPicture(_ c: AVPictureInPictureController) {
    q.async { self.pipOn = true }
  }
  func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) {
    PipChannel.ch?.invokeMethod("state", arguments: true)
  }
  func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
    q.async { self.pipOn = false }
    PipChannel.ch?.invokeMethod("state", arguments: false)
  }
  func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
    PipChannel.ch?.invokeMethod("failed", arguments: error.localizedDescription)
  }
}
'''
    ad.write_text(a)
print('picture in picture ready')

# ---------------- the video of a surah as «المشاهدة» shows it, kept in the photos; and AirPlay ----------------
# The app draws the pictures of the ayahs (the stage's own drawing) and gives them with the times they show;
# here the phone lays them over the background (the moving video looped, or the picture), puts the
# reciter's voice under them, writes the video and keeps it in the photos.
a = ad.read_text()
if 'StageChannel' not in a:
    m = re.search(r'GeneratedPluginRegistrant\.register\(with: ([^)]+)\)', a)
    reg = m.group(1)
    a = a.replace(m.group(0), m.group(0) + '\n    if let r = %s.registrar(forPlugin: "StageChannel") { StageChannel.register(with: r) }' % reg, 1)
    for imp in ('import AVKit', 'import AVFoundation', 'import Photos', 'import CoreImage'):
        if imp not in a:
            a = imp + '\n' + a
    a += r'''

/// The leave the phone gave to finish writing a video while the app is behind another.
final class StageHeld { var id = UIBackgroundTaskIdentifier.invalid }

class StageChannel: NSObject, FlutterPlugin {
  static let me = StageChannel()
  static var ch: FlutterMethodChannel?
  var picker: AVRoutePickerView?
  var session: AVAssetExportSession?
  var timer: Timer?

  static func register(with registrar: FlutterPluginRegistrar) {
    let c = FlutterMethodChannel(name: "tibyan/stage", binaryMessenger: registrar.messenger())
    ch = c
    registrar.addMethodCallDelegate(me, channel: c)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "route":
      DispatchQueue.main.async {
        self.showRoutes()
        result(true)
      }
    case "export":
      let m = call.arguments as? [String: Any] ?? [:]
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          try self.build(m, result: result)
        } catch {
          DispatchQueue.main.async { result(FlutterError(code: "fail", message: error.localizedDescription, details: nil)) }
        }
      }
    case "cancel":
      session?.cancelExport()
      result(true)
    case "mirrored":
      // the phone's screen is shown on another one now
      DispatchQueue.main.async { result(UIScreen.screens.count > 1) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // the phone's own list of screens and speakers (AirPlay), opened from the app's button
  func showRoutes() {
    guard let win = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.windows.first { $0.isKeyWindow } }).first
            ?? UIApplication.shared.windows.first, let root = win.rootViewController?.view else { return }
    let p = picker ?? AVRoutePickerView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
    p.alpha = 0.02
    p.isUserInteractionEnabled = false
    // the voice alone goes this way. Asked for as a video, a computer or a television opened an empty page for a
    // picture that never came; the picture goes by the phone's own mirroring of its screen (see showScreens in Dart)
    if #available(iOS 13.0, *) { p.prioritizesVideoDevices = false }
    if p.superview == nil { root.addSubview(p) }
    picker = p
    for v in p.subviews {
      if let b = v as? UIButton { b.sendActions(for: .touchUpInside) }
    }
  }

  struct Over { let url: URL; var from: Double }

  /// The picture of the ayah now showing, read once and kept until the next one.
  final class OverCache {
    let lock = NSLock()
    var at = -1
    var img: CIImage?
    func image(_ i: Int, _ url: URL, _ size: CGSize) -> CIImage? {
      lock.lock()
      defer { lock.unlock() }
      if i != at {
        img = CIImage(contentsOf: url).map { StageChannel.fill($0, size) }
        at = i
      }
      return img
    }
  }

  /// A picture laid to fill the frame, cut at its edges as a video fills a screen.
  static func fill(_ img: CIImage, _ size: CGSize) -> CIImage {
    let rect = CGRect(origin: .zero, size: size)
    let e = img.extent
    if e.width <= 0 || e.height <= 0 || e.width.isInfinite { return img }
    let s = max(size.width / e.width, size.height / e.height)
    let sc = img.transformed(by: CGAffineTransform(translationX: -e.origin.x, y: -e.origin.y)).transformed(by: CGAffineTransform(scaleX: s, y: s))
    let x = sc.extent
    return sc.transformed(by: CGAffineTransform(translationX: (size.width - x.width) / 2 - x.origin.x, y: (size.height - x.height) / 2 - x.origin.y)).cropped(to: rect)
  }

  func fail(_ s: String) -> NSError { NSError(domain: "stage", code: 1, userInfo: [NSLocalizedDescriptionKey: s]) }

  func build(_ m: [String: Any], result: @escaping FlutterResult) throws {
    let W = (m["w"] as? Int) ?? 1920, H = (m["h"] as? Int) ?? 1080
    let keep = (m["keep"] as? Bool) ?? true
    let size = CGSize(width: W, height: H)
    let rect = CGRect(origin: .zero, size: size)
    let comp = AVMutableComposition()
    guard let at = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw fail("audio") }
    var starts: [Double] = [], durs: [Double] = []
    var cursor = CMTime.zero
    for p in (m["audio"] as? [String]) ?? [] {
      let a = AVURLAsset(url: URL(fileURLWithPath: p))
      guard let tr = a.tracks(withMediaType: .audio).first else { continue }
      let d = a.duration
      try at.insertTimeRange(CMTimeRange(start: .zero, duration: d), of: tr, at: cursor)
      starts.append(cursor.seconds)
      durs.append(d.seconds)
      cursor = cursor + d
    }
    let total = cursor
    if total.seconds <= 0 { throw fail("no voice") }

    var overs: [Over] = []
    for o in (m["overlays"] as? [[String: Any]]) ?? [] {
      guard let p = o["img"] as? String else { continue }
      var from = ((o["from"] as? Double) ?? 0) / 1000
      if let pi = o["piece"] as? Int, pi >= 0, pi < starts.count {
        let parts = Double((o["parts"] as? Int) ?? 1), part = Double((o["part"] as? Int) ?? 0)
        from = starts[pi] + durs[pi] * part / max(parts, 1)
      }
      overs.append(Over(url: URL(fileURLWithPath: p), from: from))
    }
    overs.sort { $0.from < $1.from }

    // the picture moves: the background video over and over; else one short clip stretched under all
    guard let vt = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw fail("video") }
    let bgVideo = (m["bgVideo"] as? String) ?? ""
    var moving = false
    if !bgVideo.isEmpty {
      let a = AVURLAsset(url: URL(fileURLWithPath: bgVideo))
      if let tr = a.tracks(withMediaType: .video).first, a.duration.seconds > 0.2 {
        let d = a.duration
        var c = CMTime.zero
        while c < total {
          let len = CMTimeMinimum(d, total - c)
          try vt.insertTimeRange(CMTimeRange(start: .zero, duration: len), of: tr, at: c)
          c = c + len
        }
        moving = true
      }
    }
    if !moving {
      let blank = try makeBlank()
      let a = AVURLAsset(url: blank)
      guard let tr = a.tracks(withMediaType: .video).first else { throw fail("blank") }
      let r = CMTimeRange(start: .zero, duration: a.duration)
      try vt.insertTimeRange(r, of: tr, at: .zero)
      vt.scaleTimeRange(r, toDuration: total)
    }
    var still: CIImage? = nil
    if let bi = m["bgImage"] as? String, !bi.isEmpty { still = CIImage(contentsOf: URL(fileURLWithPath: bi)) }

    // what the drawing of each frame reads: kept still, so the frames can be drawn side by side
    let stillFilled = still.map { StageChannel.fill($0, size) }
    let black = CIImage(color: CIColor(red: 0, green: 0, blue: 0)).cropped(to: rect)
    let cache = OverCache()
    let urls = overs.map { $0.url }
    let starts2 = overs.map { $0.from }
    let isMoving = moving

    let vc = AVMutableVideoComposition(asset: comp) { req in
      let t = req.compositionTime.seconds
      var lo = 0, hi = starts2.count - 1, idx = -1
      while lo <= hi {
        let mid = (lo + hi) / 2
        if starts2[mid] <= t { idx = mid; lo = mid + 1 } else { hi = mid - 1 }
      }
      if idx < 0 && !starts2.isEmpty { idx = 0 }
      var out = black
      if let s = stillFilled {
        out = s.composited(over: out)
      } else if isMoving {
        out = StageChannel.fill(req.sourceImage, size).composited(over: out)
      }
      if idx >= 0 {
        if let o = cache.image(idx, urls[idx], size) { out = o.composited(over: out) }
      }
      req.finish(with: out.cropped(to: rect), context: nil)
    }
    vc.renderSize = size
    // twenty four pictures a second, as films have: a fifth less to draw and to write than thirty, and nothing seen of it
    vc.frameDuration = CMTime(value: 1, timescale: moving ? 24 : 15)

    let out = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("tibyan_\(Int(Date().timeIntervalSince1970)).mp4")
    try? FileManager.default.removeItem(at: out)
    // Written at the size asked for and no heavier: «the highest» wrote a file several times larger than the picture
    // needs, slower to write and too big for a phone short of room (2026-12-30). Where the phone has no such
    // writing, the highest is used as before.
    let preset = H >= 1000 ? AVAssetExportPreset1920x1080 : (H >= 700 ? AVAssetExportPreset1280x720 : AVAssetExportPreset960x540)
    guard let ex = AVAssetExportSession(asset: comp, presetName: preset) ?? AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else { throw fail("session") }
    // the room it needs, twice (the file here, then its copy among the photos): told before minutes are spent on it
    let perSecond: Double = H >= 1000 ? 1_050_000 : (H >= 700 ? 700_000 : 420_000)
    let need = Int64(total.seconds * perSecond * 2) + 60_000_000
    if let v = try? URL(fileURLWithPath: NSTemporaryDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
       let free = v.volumeAvailableCapacityForImportantUsage, free > 0, free < need {
      DispatchQueue.main.async { result(FlutterError(code: "space", message: String(need / 1_000_000), details: nil)) }
      return
    }
    ex.outputURL = out
    ex.outputFileType = .mp4
    ex.videoComposition = vc
    // made ready for the network only when it is to be sent: that is a second writing of the whole file
    ex.shouldOptimizeForNetworkUse = !keep
    session = ex
    // a moment behind another app (a call, a notice pulled down) does not stop the writing
    let held = StageHeld()
    let letGo: () -> Void = {
      DispatchQueue.main.async {
        if held.id != .invalid {
          UIApplication.shared.endBackgroundTask(held.id)
          held.id = .invalid
        }
      }
    }
    DispatchQueue.main.sync {
      held.id = UIApplication.shared.beginBackgroundTask(withName: "video") { letGo() }
    }
    DispatchQueue.main.async {
      self.timer?.invalidate()
      self.timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
        StageChannel.ch?.invokeMethod("progress", arguments: Double(ex.progress))
      }
    }
    ex.exportAsynchronously {
      DispatchQueue.main.async {
        self.timer?.invalidate()
        self.timer = nil
      }
      if ex.status == .completed {
        // to be shared: the app is told where it stands, and it is not put in the photos
        if keep { self.save(out, result, done: letGo) } else { letGo(); DispatchQueue.main.async { result(out.path) } }
      } else {
        letGo()
        try? FileManager.default.removeItem(at: out)
        let e = ex.error as NSError?
        // no room left; or the app was behind another for too long; or whatever else the phone says
        let away = e?.domain == AVFoundationErrorDomain && (e?.code == AVError.Code.operationInterrupted.rawValue || e?.code == AVError.Code.sessionWasInterrupted.rawValue)
        let code = StageChannel.noRoom(e) ? "space" : (away ? "away" : "fail")
        DispatchQueue.main.async { result(FlutterError(code: code, message: code == "space" ? "" : "\(e?.domain ?? "") \(e?.code ?? 0) \(e?.localizedDescription ?? "")", details: nil)) }
      }
    }
  }

  /// The phone said it has no room: in writing the file, or in taking it among the photos.
  static func noRoom(_ e: NSError?) -> Bool {
    guard let e = e else { return false }
    if e.domain == NSCocoaErrorDomain && e.code == NSFileWriteOutOfSpaceError { return true }
    if e.domain == NSPOSIXErrorDomain && e.code == 28 { return true }
    if e.domain == AVFoundationErrorDomain && e.code == AVError.Code.diskFull.rawValue { return true }
    if e.domain == "PHPhotosErrorDomain" && e.code == 3305 { return true }
    if let u = e.userInfo[NSUnderlyingErrorKey] as? NSError { return noRoom(u) }
    return false
  }

  func save(_ url: URL, _ result: @escaping FlutterResult, done: @escaping () -> Void = {}) {
    let put = {
      PHPhotoLibrary.shared().performChanges({
        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
      }) { ok, e in
        try? FileManager.default.removeItem(at: url)
        done()
        let n = e as NSError?
        DispatchQueue.main.async {
          if ok {
            result(true)
          } else if StageChannel.noRoom(n) {
            result(FlutterError(code: "space", message: "", details: nil))
          } else {
            result(FlutterError(code: "save", message: "\(n?.domain ?? "") \(n?.code ?? 0) \(n?.localizedDescription ?? "")", details: nil))
          }
        }
      }
    }
    let denied = {
      try? FileManager.default.removeItem(at: url)
      done()
      DispatchQueue.main.async { result(FlutterError(code: "denied", message: "", details: nil)) }
    }
    if #available(iOS 14, *) {
      PHPhotoLibrary.requestAuthorization(for: .addOnly) { s in
        if s == .authorized || s == .limited { put() } else { denied() }
      }
    } else {
      PHPhotoLibrary.requestAuthorization { s in
        if s == .authorized { put() } else { denied() }
      }
    }
  }

  // a short dark clip, stretched under the whole voice when the background does not move
  func makeBlank() throws -> URL {
    let u = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("tibyan_blank.mp4")
    if FileManager.default.fileExists(atPath: u.path) { return u }
    let w = try AVAssetWriter(outputURL: u, fileType: .mp4)
    let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 64, AVVideoHeightKey: 36])
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 64, kCVPixelBufferHeightKey as String: 36,
    ])
    w.add(inp)
    w.startWriting()
    w.startSession(atSourceTime: .zero)
    for i in 0..<2 {
      var pb: CVPixelBuffer?
      CVPixelBufferCreate(nil, 64, 36, kCVPixelFormatType_32BGRA, nil, &pb)
      guard let b = pb else { continue }
      CVPixelBufferLockBaseAddress(b, [])
      if let base = CVPixelBufferGetBaseAddress(b) { memset(base, 0, CVPixelBufferGetDataSize(b)) }
      CVPixelBufferUnlockBaseAddress(b, [])
      var tries = 0
      while !inp.isReadyForMoreMediaData && tries < 2000 { usleep(1000); tries += 1 }
      ad.append(b, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 1))
    }
    inp.markAsFinished()
    w.endSession(atSourceTime: CMTime(value: 2, timescale: 1))
    let sem = DispatchSemaphore(value: 0)
    w.finishWriting { sem.signal() }
    sem.wait()
    if w.status != .completed { throw fail("blank") }
    return u
  }
}
'''
    ad.write_text(a)
print('stage video ready')
