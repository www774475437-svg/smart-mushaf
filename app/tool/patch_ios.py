"""يهيّئ مشروع الآيفون بعد إنشائه: الاسم والمعرّف والأيقونة وشاشة الفتح وما يُسمح للتطبيق به."""
import json, os, pathlib, plistlib, re
from PIL import Image
BID, HOST = 'com.abualathari.ajwiba', 'ajwiba.pages.dev'
ios = pathlib.Path('ios'); fb = json.load(open('fb.json'))
p = ios / 'Runner/Info.plist'; d = plistlib.loads(p.read_bytes())
d.update({'CFBundleDisplayName': 'أجوبة العلماء', 'CFBundleName': 'Ajwiba', 'CFBundleDevelopmentRegion': 'ar', 'CFBundleLocalizations': ['ar'], 'ITSAppUsesNonExemptEncryption': False,
          'UIBackgroundModes': ['audio', 'remote-notification'], 'LSApplicationQueriesSchemes': ['https', 'tg', 'whatsapp'], 'FlutterDeepLinkingEnabled': False,
          'NSLocationWhenInUseUsageDescription': 'لحساب أوقات الصلاة واتجاه القبلة في جهازك. لا يُرسل موقعك إلى أحد.',
          'NSLocationAlwaysAndWhenInUseUsageDescription': 'لحساب أوقات الصلاة واتجاه القبلة في جهازك. لا يُرسل موقعك إلى أحد.',
          'NSMotionUsageDescription': 'لتدور بوصلة القبلة مع حركة الجوال.',
          'UISupportedInterfaceOrientations': ['UIInterfaceOrientationPortrait']})
urls = [{'CFBundleTypeRole': 'Viewer', 'CFBundleURLName': BID, 'CFBundleURLSchemes': ['ajwiba']}]
if fb['GOOGLE_IOS']:
    d['GIDClientID'] = fb['GOOGLE_IOS']; urls.append({'CFBundleTypeRole': 'Editor', 'CFBundleURLSchemes': ['.'.join(reversed(fb['GOOGLE_IOS'].split('.')))]})
d['CFBundleURLTypes'] = urls; p.write_bytes(plistlib.dumps(d))
pod = ios / 'Podfile'
if pod.exists():
    s = pod.read_text(); s = re.sub(r"#?\s*platform :ios, '[\d.]+'", "platform :ios, '15.0'", s, count=1); pod.write_text(s)
pbx = ios / 'Runner.xcodeproj/project.pbxproj'; s = pbx.read_text()
s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;', s)
team, prof, extra = os.environ.get('APPLE_TEAM_ID', ''), os.environ.get('PROFILE_NAME', ''), ''
if team: extra += '\n\t\t\t\tDEVELOPMENT_TEAM = %s;' % team
if team and prof and os.environ.get('SIGN_IN_BUILD') == '1':
    extra += '\n\t\t\t\tCODE_SIGN_STYLE = Manual;\n\t\t\t\t"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "Apple Distribution";\n\t\t\t\tPROVISIONING_PROFILE_SPECIFIER = "%s";' % prof
assert 'PRODUCT_BUNDLE_IDENTIFIER = %s;' % BID in s
s = s.replace('PRODUCT_BUNDLE_IDENTIFIER = %s;' % BID, 'PRODUCT_BUNDLE_IDENTIFIER = %s;%s' % (BID, extra)); s = re.sub(r'TARGETED_DEVICE_FAMILY = "?[\d,]+"?;', 'TARGETED_DEVICE_FAMILY = 1;', s)
(ios / 'Runner/Runner.entitlements').write_bytes(plistlib.dumps({'aps-environment': 'production', 'com.apple.developer.applesignin': ['Default'], 'com.apple.developer.associated-domains': ['applinks:' + HOST]}))
if 'CODE_SIGN_ENTITLEMENTS' not in s: s = s.replace('INFOPLIST_FILE = Runner/Info.plist;', 'INFOPLIST_FILE = Runner/Info.plist;\n\t\t\t\tCODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;')
assert s.count('CODE_SIGN_ENTITLEMENTS') >= 3; pbx.write_text(s)
fw = ios / 'Flutter/AppFrameworkInfo.plist'
if fw.exists(): fw.write_text(re.sub(r'(<key>MinimumOSVersion</key>\s*<string>)[0-9.]+(</string>)', r'\g<1>15.0\2', fw.read_text()))
big = Image.open('assets/images/icon.png').convert('RGB').resize((1024, 1024), Image.LANCZOS)
ic = ios / 'Runner/Assets.xcassets/AppIcon.appiconset'
for e in json.loads((ic / 'Contents.json').read_text())['images']:
    if 'filename' in e: px = round(float(e['size'].split('x')[0]) * int(e['scale'][0])); big.resize((px, px), Image.LANCZOS).save(ic / e['filename'])
# شاشة الفتح: العلامة وحدها على لون الأيقونة
li = ios / 'Runner/Assets.xcassets/LaunchImage.imageset'; fg = Image.open('tool/icon_fg.png').convert('RGBA')
for k in (1, 2, 3): fg.resize((190 * k, 190 * k), Image.LANCZOS).save(li / ('LaunchImage%s.png' % ('' if k == 1 else f'@{k}x')))
sb = ios / 'Runner/Base.lproj/LaunchScreen.storyboard'; t = sb.read_text()
t = re.sub(r'<color key="backgroundColor"[^>]*/>', '<color key="backgroundColor" red="0.0588" green="0.2980" blue="0.3608" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>', t, count=1); t = re.sub(r'<image name="LaunchImage"[^>]*/>', '<image name="LaunchImage" width="190" height="190"/>', t); sb.write_text(t)
print('ios ready', 'team' if team else 'no team')
