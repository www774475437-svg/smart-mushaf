"""Adjusts the Android project that `flutter create` generates in CI."""
import os
import pathlib
import re
import shutil

app = pathlib.Path('android/app')
key = os.environ.get('KEY_PATH', '')
pw = os.environ.get('KEY_PASS', '')

kts = app / 'build.gradle.kts'
groovy = app / 'build.gradle'
if kts.exists():
    s = kts.read_text()
    if key and 'create("release")' not in s:
        block = (
            '    signingConfigs {\n'
            '        create("release") {\n'
            f'            storeFile = file("{key}")\n'
            f'            storePassword = "{pw}"\n'
            '            keyAlias = "mushaf"\n'
            f'            keyPassword = "{pw}"\n'
            '        }\n'
            '    }\n\n'
            '    buildTypes {'
        )
        s = re.sub(r'^\s*buildTypes\s*\{', '\n' + block, s, count=1, flags=re.M)
        s = s.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("release")')
    s = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', s)
    # the notifications plugin needs core library desugaring
    if 'isCoreLibraryDesugaringEnabled' not in s:
        s = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', s, count=1)
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    kts.write_text(s)
    print(s)
elif groovy.exists():
    s = groovy.read_text()
    if key and 'signingConfigs' not in s:
        block = (
            '    signingConfigs {\n'
            '        release {\n'
            f'            storeFile file("{key}")\n'
            f'            storePassword "{pw}"\n'
            '            keyAlias "mushaf"\n'
            f'            keyPassword "{pw}"\n'
            '        }\n'
            '    }\n\n'
            '    buildTypes {'
        )
        s = re.sub(r'^\s*buildTypes\s*\{', '\n' + block, s, count=1, flags=re.M)
        s = s.replace('signingConfig signingConfigs.debug', 'signingConfig signingConfigs.release')
    s = re.sub(r'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 23', s)
    if 'coreLibraryDesugaringEnabled' not in s:
        s = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        coreLibraryDesugaringEnabled true', s, count=1)
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    groovy.write_text(s)

man = app / 'src/main/AndroidManifest.xml'
m = man.read_text()
perms = (
    '    <uses-permission android:name="android.permission.INTERNET"/>\n'
    '    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n'
    '    <uses-permission android:name="android.permission.WAKE_LOCK"/>\n'
    '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>\n'
    '    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n'
    '    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n'
    '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>\n'
    '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
    '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
    '    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>\n'
)
if 'android.permission.INTERNET' not in m:
    m = re.sub(r'(<manifest[^>]*>)', r'\1\n' + perms, m, count=1)
m = re.sub(r'android:label="[^"]*"', 'android:label="المصحف الذكي"', m, count=1)
# background playback with lock-screen controls (just_audio_background)
m = m.replace('android:name=".MainActivity"', 'android:name="com.ryanheise.audioservice.AudioServiceActivity"')
if 'com.ryanheise.audioservice.AudioService"' not in m:
    svc = (
        '        <service android:name="com.ryanheise.audioservice.AudioService"\n'
        '            android:foregroundServiceType="mediaPlayback" android:exported="true">\n'
        '            <intent-filter><action android:name="android.media.browse.MediaBrowserService"/></intent-filter>\n'
        '        </service>\n'
        '        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true">\n'
        '            <intent-filter><action android:name="android.intent.action.MEDIA_BUTTON"/></intent-filter>\n'
        '        </receiver>\n'
    )
    m = m.replace('</application>', svc + '    </application>', 1)
if 'ScheduledNotificationReceiver' not in m:
    nrx = (
        '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>\n'
        '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
        '            <intent-filter>\n'
        '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
        '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
        '                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>\n'
        '            </intent-filter>\n'
        '        </receiver>\n'
    )
    m = m.replace('</application>', nrx + '    </application>', 1)

extra = (
    '        <intent><action android:name="android.speech.RecognitionService"/></intent>\n'
    '        <intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>\n'
    '        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>\n'
)
if '<queries>' in m:
    m = m.replace('<queries>', '<queries>\n' + extra, 1)
else:
    m = m.replace('</manifest>', '    <queries>\n' + extra + '    </queries>\n</manifest>')
man.write_text(m)
print(m)

res = app / 'src/main/res'
for d in pathlib.Path('tool/res').iterdir():
    tgt = res / d.name
    tgt.mkdir(parents=True, exist_ok=True)
    for f in d.iterdir():
        shutil.copy(f, tgt / f.name)

# the sounds of the prayer alert: a notification can only sound a file kept among the app's raw resources
(res / 'raw').mkdir(parents=True, exist_ok=True)
for f in pathlib.Path('assets/sounds').glob('alert*.*'):
    shutil.copy(f, res / 'raw' / f.name)
# the openings of the adhan voices, each under its own name
for f in pathlib.Path('assets/adhan').glob('*.mp3'):
    shutil.copy(f, res / 'raw' / f'adhan_{f.name}')
# the build must not strip them as unused: they are named only at run time
(res / 'raw/keep.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@raw/alert*,@raw/adhan_*"/>\n')

# ---------------- home-screen widgets ----------------
WIDGETS = [
    ('PrayerWidget', 'أوقات الصلاة', 250, 80),
    ('ContinueWidget', 'متابعة القراءة', 180, 60),
    ('KhatmaWidget', 'ورد الختمة', 180, 60),
    ('AyahWidget', 'آية اليوم', 250, 80),
    ('ReviewWidget', 'مراجعة اليوم', 180, 60),
    ('StreakWidget', 'أيام متتالية', 110, 60),
    ('TasmeeWidget', 'تسميع سريع', 110, 60),
    ('PlayerWidget', 'تشغيل التلاوة', 180, 60),
    ('MajlisWidget', 'مجلس الحفاظ', 180, 60),
    ('FawasilWidget', 'الفواصل', 250, 60),
    ('HifzWidget', 'ورد الحفظ اليوم', 180, 60),
]
kdir = None
for d in (app / 'src/main/kotlin').rglob('MainActivity.kt'):
    kdir = d.parent
if kdir is None:
    kdir = app / 'src/main/kotlin/com/abualathari/smart_mushaf'
    kdir.mkdir(parents=True, exist_ok=True)
shutil.copy('tool/widgets/Widgets.kt', kdir / 'Widgets.kt')
(res / 'drawable').mkdir(parents=True, exist_ok=True)
(res / 'layout').mkdir(parents=True, exist_ok=True)
(res / 'xml').mkdir(parents=True, exist_ok=True)
(res / 'drawable/widget_bg.xml').write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient android:angle="315" android:startColor="#0B4436" android:endColor="#167A61"/>
    <corners android:radius="22dp"/>
</shape>
""")
(res / 'drawable/widget_cell.xml').write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#22FFFFFF"/>
    <corners android:radius="14dp"/>
</shape>
""")
(res / 'layout/widget_card.xml').write_text("""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/w_root" android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="vertical" android:gravity="center" android:padding="12dp"
    android:layoutDirection="rtl" android:background="@drawable/widget_bg">
    <TextView android:id="@+id/w_title" android:layout_width="match_parent" android:layout_height="wrap_content"
        android:gravity="center" android:textColor="#E3C66B" android:textSize="12sp" android:maxLines="1"/>
    <TextView android:id="@+id/w_main" android:layout_width="match_parent" android:layout_height="wrap_content"
        android:gravity="center" android:textColor="#FFFFFF" android:textSize="19sp" android:textStyle="bold"
        android:maxLines="2" android:ellipsize="end" android:paddingTop="2dp"/>
    <TextView android:id="@+id/w_sub" android:layout_width="match_parent" android:layout_height="wrap_content"
        android:gravity="center" android:textColor="#CCFFFFFF" android:textSize="11sp" android:maxLines="2"
        android:ellipsize="end" android:paddingTop="2dp"/>
</LinearLayout>
""")
cells = ''
for i, colr in enumerate(['#F08A80', '#F1D06B', '#8FD19A', '#8DB8F0']):
    cells += f"""    <TextView android:id="@+id/f{i}" android:layout_width="0dp" android:layout_height="match_parent"
        android:layout_weight="1" android:layout_margin="3dp" android:gravity="center" android:textColor="{colr}"
        android:textSize="12sp" android:textStyle="bold" android:maxLines="2" android:background="@drawable/widget_cell"/>
"""
(res / 'layout/widget_fawasil.xml').write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent" android:layout_height="match_parent" android:orientation="horizontal"
    android:padding="8dp" android:layoutDirection="rtl" android:background="@drawable/widget_bg">
{cells}</LinearLayout>
""")
recv = ''
for name, label, w, h in WIDGETS:
    layout = 'widget_fawasil' if name == 'FawasilWidget' else 'widget_card'
    (res / f'xml/w_{name.lower()}.xml').write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="{w}dp" android:minHeight="{h}dp" android:updatePeriodMillis="1800000"
    android:initialLayout="@layout/{layout}" android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen"/>
""")
    recv += (
        f'        <receiver android:name=".{name}" android:exported="true" android:label="{label}">\n'
        '            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>\n'
        f'            <meta-data android:name="android.appwidget.provider" android:resource="@xml/w_{name.lower()}"/>\n'
        '        </receiver>\n'
    )
m = man.read_text()
if '.PrayerWidget' not in m:
    m = m.replace('</application>', recv + '    </application>', 1)
    # links from the widgets open the app
    m = m.replace('<category android:name="android.intent.category.LAUNCHER"/>\n            </intent-filter>',
                  '<category android:name="android.intent.category.LAUNCHER"/>\n            </intent-filter>\n'
                  '            <intent-filter><action android:name="es.antonborri.home_widget.action.LAUNCH"/></intent-filter>', 1)
    if 'home_widget.action.LAUNCH' not in m:
        m = re.sub(r'(</intent-filter>)', r'\1\n            <intent-filter><action android:name="es.antonborri.home_widget.action.LAUNCH"/></intent-filter>', m, count=1)
    man.write_text(m)
print('android patched')

# ---------------- rules for the code shrinker ----------------
# Without these the shrinker removes classes that are only reached by name, and the app
# stops the moment it opens (WorkManager's database), or when a reminder is saved.
(app / 'proguard-rules.pro').write_text("""
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.** { *; }
-keep class androidx.work.** { *; }
-keep class androidx.startup.** { *; }
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.k2fsa.sherpa.onnx.** { *; }
-dontwarn com.google.errorprone.annotations.**
""")
for f in (app / 'build.gradle.kts', app / 'build.gradle'):
    if f.exists():
        g = f.read_text()
        if 'proguard-rules.pro' not in g:
            if f.suffix == '.kts':
                g = re.sub(r'(buildTypes\s*\{\s*release\s*\{)', r'\1\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")', g, count=1)
            else:
                g = re.sub(r'(buildTypes\s*\{\s*release\s*\{)', r"\1\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'", g, count=1)
            f.write_text(g)
        print('proguard wired:', 'proguard-rules.pro' in g)

# lint itself breaks on the Firebase plugin in a release build (a fault in lint, not in the app): the
# release checks of lint are left out, the compiling and the tests of the build stay as they are
for f in (pathlib.Path('android/build.gradle.kts'), pathlib.Path('android/build.gradle')):
    if f.exists():
        t = f.read_text()
        if 'lintVital' not in t:
            t += '\nsubprojects {\n    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }\n}\n'
            f.write_text(t)
