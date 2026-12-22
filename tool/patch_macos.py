"""Settings of the Mac version: name, window size, permissions, minimum system."""
import pathlib, plistlib, re

m = pathlib.Path('macos')

# name shown under the icon and in the menu bar
cfg = m / 'Runner/Configs/AppInfo.xcconfig'
s = cfg.read_text()
s = re.sub(r'PRODUCT_NAME = .*', 'PRODUCT_NAME = Tibyan Al-Quran', s)
cfg.write_text(s)

p = m / 'Runner/Info.plist'
d = plistlib.loads(p.read_bytes())
d['CFBundleDisplayName'] = 'تبيان القرآن'
d['NSCameraUsageDescription'] = 'تُستخدم الكاميرا لقراءة الرمز المطبوع على شهادات «المجلس» للتحقق منها.'
d['NSMicrophoneUsageDescription'] = 'يستعمل التطبيق الميكروفون للتسميع ومتابعة تلاوتك.'
d['NSLocationUsageDescription'] = 'يستعمل التطبيق موقعك لحساب أوقات الصلاة واتجاه القبلة.'
d['NSLocationWhenInUseUsageDescription'] = d['NSLocationUsageDescription']
d['LSApplicationCategoryType'] = 'public.app-category.education'
d['ITSAppUsesNonExemptEncryption'] = False
d['CFBundleURLTypes'] = [{'CFBundleTypeRole': 'Editor', 'CFBundleURLSchemes': ['smartmushaf']}]
p.write_bytes(plistlib.dumps(d))

# what the app may use: internet, microphone, location, files the user picks
ent = {
    'com.apple.security.app-sandbox': True,
    'com.apple.security.network.client': True,
    'com.apple.security.device.audio-input': True,
    'com.apple.security.device.camera': True,
    'com.apple.security.personal-information.location': True,
    'com.apple.security.files.user-selected.read-write': True,
    'com.apple.security.files.downloads.read-write': True,
}
for name in ('DebugProfile.entitlements', 'Release.entitlements'):
    f = m / 'Runner' / name
    e = plistlib.loads(f.read_bytes()) if f.exists() else {}
    e.update(ent)
    f.write_bytes(plistlib.dumps(e))

# a phone-shaped window to start with
w = m / 'Runner/MainFlutterWindow.swift'
s = w.read_text()
s = s.replace('let windowFrame = self.frame',
              'var windowFrame = self.frame\n    windowFrame.size = NSSize(width: 520, height: 900)')
w.write_text(s)

# Firebase and the other plugins need macOS 10.15 or newer
pod = m / 'Podfile'
s = pod.read_text()
s = re.sub(r"#?\s*platform :osx, '[\d.]+'", "platform :osx, '10.15'", s, count=1)
pod.write_text(s)
pbx = m / 'Runner.xcodeproj/project.pbxproj'
s = pbx.read_text()
s = re.sub(r'MACOSX_DEPLOYMENT_TARGET = [\d.]+;', 'MACOSX_DEPLOYMENT_TARGET = 10.15;', s)
pbx.write_text(s)
print('mac patched')
