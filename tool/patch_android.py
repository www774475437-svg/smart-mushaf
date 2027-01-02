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
# the name under the icon follows the phone: the app's Arabic name on an Arabic phone, English on every other
m = re.sub(r'android:label="[^"]*"', 'android:label="@string/tibyan_label"', m, count=1)
for folder, label in (('values', 'Tibyan Quran'), ('values-ar', 'تبيان القرآن')):
    d = app / 'src/main/res' / folder
    d.mkdir(parents=True, exist_ok=True)
    (d / 'tibyan_label.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <string name="tibyan_label">{label}</string>\n</resources>\n', encoding='utf-8')
# background playback with lock-screen controls (just_audio_background)
# MainActivity itself is a kind of AudioServiceActivity (written below), so the lock-screen player keeps working
# and the app can also switch its icon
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
_w = (kdir / 'Widgets.kt').read_text().replace('AudioServiceActivity::class.java', 'MainActivity::class.java')
(kdir / 'Widgets.kt').write_text(_w.replace('import com.ryanheise.audioservice.AudioServiceActivity\n', ''))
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


# ---------------- the app icon the reader chooses in the settings ----------------
# Each icon is an alias of the main screen; only one of them is on at a time.
ICONS = [('IconMain', 'ic_launcher', True), ('IconStand', 'ic_launcher_stand', False), ('IconSilver', 'ic_launcher_silverm', False), ('IconVelvet', 'ic_launcher_velvet', False), ('IconMaroon', 'ic_launcher_maroon', False), ('IconTeal', 'ic_launcher_teal', False), ('IconGold', 'ic_launcher_gold', False), ('IconFlatGreen', 'ic_launcher_flatgreen', False), ('IconBlack', 'ic_launcher_black', False), ('IconNavy', 'ic_launcher_navy', False), ('IconClassic', 'ic_launcher_classic', False)]
mk = kdir / 'MainActivity.kt'
pkg = 'com.abualathari.smart_mushaf'
if mk.exists():
    mm = re.search(r'^package\s+([\w.]+)', mk.read_text(), re.M)
    if mm:
        pkg = mm.group(1)
names = ', '.join('"%s"' % n for n, _, _ in ICONS)
mk.write_text(f"""package {pkg}

import android.content.ComponentName
import android.content.pm.PackageManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {{
    private val icons = listOf({names})

    override fun onNewIntent(intent: android.content.Intent) {{
        super.onNewIntent(intent)
        TibyanExtra.heard(intent, true)
    }}

    private fun comp(n: String) = ComponentName(packageName, "{pkg}." + n)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        TibyanExtra.wire(applicationContext, flutterEngine)
        TibyanExtra.heard(intent, false)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tibyan/icon").setMethodCallHandler {{ call, result ->
            when (call.method) {{
                "supported" -> result.success(true)
                "car" -> {{
                    var car = false
                    try {{
                        val um = getSystemService(android.content.Context.UI_MODE_SERVICE) as android.app.UiModeManager
                        car = um.currentModeType == android.content.res.Configuration.UI_MODE_TYPE_CAR
                    }} catch (e: Exception) {{ }}
                    result.success(car)
                }}
                "device" -> {{
                    // the kind of phone and its system, for the report of a fault
                    result.success(android.os.Build.MANUFACTURER + " " + android.os.Build.MODEL + " • Android " + android.os.Build.VERSION.RELEASE)
                }}
                "free" -> {{
                    // how much room is left on the phone, in bytes (-1: not known)
                    var n = -1L
                    try {{
                        n = android.os.StatFs(filesDir.path).availableBytes
                    }} catch (e: Exception) {{ }}
                    result.success(n)
                }}
                "mark" -> {{
                    // the system's own mark of this phone for this app: it stays when the app is deleted and installed again
                    var m = ""
                    try {{
                        m = android.provider.Settings.Secure.getString(contentResolver, android.provider.Settings.Secure.ANDROID_ID) ?: ""
                    }} catch (e: Exception) {{ }}
                    result.success(m)
                }}
                "get" -> {{
                    var cur = ""
                    try {{
                        for (n in icons.drop(1)) {{
                            if (packageManager.getComponentEnabledSetting(comp(n)) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) cur = n
                        }}
                    }} catch (e: Exception) {{ }}
                    result.success(cur)
                }}
                "set" -> {{
                    val want = (call.arguments as? String)?.takeIf {{ it.isNotEmpty() }} ?: icons[0]
                    if (want !in icons) {{
                        result.success(false)
                    }} else {{
                        try {{
                            val pm = packageManager
                            // the chosen one first, so the app is never left without an icon
                            pm.setComponentEnabledSetting(comp(want), PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP)
                            for (n in icons) {{
                                if (n != want) pm.setComponentEnabledSetting(comp(n), PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP)
                            }}
                            result.success(true)
                        }} catch (e: Exception) {{
                            result.success(false)
                        }}
                    }}
                }}
                else -> result.notImplemented()
            }}
        }}
    }}
}}
""")
m = man.read_text()
if 'IconMain' not in m:
    launcher = re.compile(r'\s*<intent-filter>\s*<action android:name="android.intent.action.MAIN"\s*/>\s*'
                          r'<category android:name="android.intent.category.LAUNCHER"\s*/>\s*</intent-filter>')
    m, n = launcher.subn('', m, count=1)
    assert n == 1, 'launcher entry not found'
    al = ''
    for name, mip, on in ICONS:
        al += (f'        <activity-alias android:name="{pkg}.{name}" android:targetActivity=".MainActivity"\n'
               f'            android:icon="@mipmap/{mip}" android:roundIcon="@mipmap/{mip}" android:exported="true"'
               f' android:enabled="{"true" if on else "false"}">\n'
               '            <intent-filter>\n'
               '                <action android:name="android.intent.action.MAIN"/>\n'
               '                <category android:name="android.intent.category.LAUNCHER"/>\n'
               '            </intent-filter>\n'
               '        </activity-alias>\n')
    m = m.replace('</application>', al + '    </application>', 1)
    assert 'android:name=".MainActivity"' in m, 'main screen is not .MainActivity'
    man.write_text(m)
print('icons ready:', pkg)

# ---------------- the web page's guard, the reason of the last end, and what is asked by voice ----------------
jd = app / 'src/main/java' / pkg.replace('.', '/')
jd.mkdir(parents=True, exist_ok=True)
(jd / 'TibyanExtra.java').write_text(pathlib.Path('tool/widgets/TibyanExtra.java').read_text(encoding='utf-8').replace('__PKG__', pkg), encoding='utf-8')
m = man.read_text()
if 'MEDIA_PLAY_FROM_SEARCH' not in m:
    # Google's assistant: «شغّل سورة الملك» in this app
    i = m.index('android:name=".MainActivity"')
    j = m.index('</activity>', i)
    m = m[:j] + ('    <intent-filter>\n'
                 '                <action android:name="android.media.action.MEDIA_PLAY_FROM_SEARCH"/>\n'
                 '                <category android:name="android.intent.category.DEFAULT"/>\n'
                 '            </intent-filter>\n        ') + m[j:]
if os.environ.get('CAR') == '1' and 'gms.car.application' not in m:
    # the car's screen (Android Auto): the app is one of those that play sound
    (res / 'xml').mkdir(parents=True, exist_ok=True)
    (res / 'xml/automotive_app_desc.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<automotiveApp>\n    <uses name="media"/>\n</automotiveApp>\n')
    m = m.replace('</application>', '        <meta-data android:name="com.google.android.gms.car.application" android:resource="@xml/automotive_app_desc"/>\n    </application>', 1)
# Android draws with the older, long-proven way (Skia), not the new one (Impeller): on some Samsung
# phones the new one drew words of the mushaf page faded and smeared, and hung at every turn of a page
# (each mushaf page has a font of its own, some six hundred of them). The iPhone is not touched.
if 'io.flutter.embedding.android.EnableImpeller' not in m:
    m = m.replace('</application>', '        <meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="false"/>\n    </application>', 1)
# The alerts that come while the app is closed (Firebase Messaging): the channel Android draws them in. The app's marks
# at Firebase are NOT written here as resources (no firebase.xml): Firebase is made ready from the app's own code as it
# always was (lib/services/cloud.dart), and nothing of that is changed (2027-01-02). If an alert is found not to show
# while the app is closed, the resources are the next thing to add, with the very values of cloud.dart.
if 'default_notification_channel_id' not in m:
    m = m.replace('</application>', '        <meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="tibyan_push"/>\n    </application>', 1)
man.write_text(m)
print('voice and car ready')
