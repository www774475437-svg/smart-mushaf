# Adds the home/lock-screen widgets and the Apple Watch app to the generated iOS project.
require 'xcodeproj'
require 'fileutils'

team = ENV['APPLE_TEAM_ID'].to_s
build_name = ENV['BUILD_NAME'] || '1.0.0'
build_num = ENV['BUILD_NUM'] || '1'
proj_path = 'ios/Runner.xcodeproj'
proj = Xcodeproj::Project.open(proj_path)
app = proj.targets.find { |t| t.name == 'Runner' }
raise 'no Runner target' unless app

def copy_dir(src, dst)
  FileUtils.mkdir_p(dst)
  Dir.glob("#{src}/*").each { |f| FileUtils.cp(f, dst) }
end

copy_dir('tool/ios_ext/Widgets', 'ios/TibyanWidgets')
copy_dir('tool/ios_ext/Watch', 'ios/TibyanWatch') if ENV['WITH_WATCH'] == '1'

# the app itself shares the group with the widgets
# the app itself: the shared group, and entry with the Apple account
# and, where the app's identifier has the right (tool/enable_push.py said so), the alerts that come while it is closed
push = ENV['PUSH'] == '1' ? "\t<key>aps-environment</key>\n\t<string>production</string>\n" : ''
File.write('ios/Runner/Runner.entitlements', File.read('tool/ios_ext/Widgets/Widgets.entitlements').sub('</dict>', "\t<key>com.apple.developer.applesignin</key>\n\t<array><string>Default</string></array>\n#{push}</dict>"))
app.build_configurations.each do |c|
  c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
end

def common(t, team, name, num)
  t.build_configurations.each do |c|
    s = c.build_settings
    s['DEVELOPMENT_TEAM'] = team unless team.empty?
    s['CODE_SIGN_STYLE'] = 'Manual'
    s['MARKETING_VERSION'] = name
    s['CURRENT_PROJECT_VERSION'] = num
    s['SWIFT_VERSION'] = '5.0'
    s['GENERATE_INFOPLIST_FILE'] = 'NO'
    s['SKIP_INSTALL'] = 'YES'
    s['FLUTTER_BUILD_NAME'] = name
    s['FLUTTER_BUILD_NUMBER'] = num
  end
end

# ---------------- widgets ----------------
w = proj.new_target(:app_extension, 'TibyanWidgets', :ios, '16.0')
wg = proj.main_group.new_group('TibyanWidgets', 'TibyanWidgets')
w.add_file_references([wg.new_file('TibyanWidgets.swift')])
wg.new_file('Info.plist')
wg.new_file('Widgets.entitlements')
w.add_system_framework('WidgetKit')
w.add_system_framework('SwiftUI')
common(w, team, build_name, build_num)
w.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.abualathari.smartMushaf.Widgets'
  s['INFOPLIST_FILE'] = 'TibyanWidgets/Info.plist'
  s['CODE_SIGN_ENTITLEMENTS'] = 'TibyanWidgets/Widgets.entitlements'
  s['PRODUCT_NAME'] = 'TibyanWidgets'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
end
app.add_dependency(w)
embed = app.new_copy_files_build_phase('Embed App Extensions')
embed.dst_subfolder_spec = '13'
bf = embed.add_file_reference(w.product_reference, true)
bf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

with_watch = ENV['WITH_WATCH'] == '1'
if with_watch
# ---------------- Apple Watch ----------------
wa = proj.new_target(:application, 'TibyanWatch', :watchos, '10.0')
wag = proj.main_group.new_group('TibyanWatch', 'TibyanWatch')
wa.add_file_references([wag.new_file('TibyanWatchApp.swift')])
common(wa, team, build_name, build_num)
wa.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.abualathari.smartMushaf.watchkitapp'
  s['PRODUCT_NAME'] = 'TibyanWatch'
  s['SDKROOT'] = 'watchos'
  s['SUPPORTED_PLATFORMS'] = 'watchos watchsimulator'
  s['ALLOW_TARGET_PLATFORM_SPECIALIZATION'] = 'NO'
  s.delete('IPHONEOS_DEPLOYMENT_TARGET')
  s['WATCHOS_DEPLOYMENT_TARGET'] = '10.0'
  s['TARGETED_DEVICE_FAMILY'] = '4'
  s['GENERATE_INFOPLIST_FILE'] = 'YES'
  s['INFOPLIST_KEY_CFBundleDisplayName'] = 'تبيان'
  s['INFOPLIST_KEY_WKCompanionAppBundleIdentifier'] = 'com.abualathari.smartMushaf'
  s['INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp'] = 'NO'
  s['INFOPLIST_KEY_UISupportedInterfaceOrientations'] = 'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown'
  s['ASSETCATALOG_COMPILER_APPICON_NAME'] = 'AppIcon'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks']
end
# the watch's icon, from the app's own
assets = 'ios/TibyanWatch/Assets.xcassets'
FileUtils.mkdir_p("#{assets}/AppIcon.appiconset")
File.write("#{assets}/Contents.json", '{"info":{"author":"xcode","version":1}}')
File.write("#{assets}/AppIcon.appiconset/Contents.json",
           '{"images":[{"filename":"icon.png","idiom":"universal","platform":"watchos","size":"1024x1024"}],"info":{"author":"xcode","version":1}}')
icon = "#{assets}/AppIcon.appiconset/icon.png"
src = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png'
src = 'assets/images/logo.png' unless File.exist?(src)
system('sips', '-s', 'format', 'png', '-z', '1024', '1024', src, '--out', icon) || raise('watch icon not made')
raise 'watch icon missing' unless File.exist?(icon)
puts "watch icon: #{File.size(icon)} bytes"
wa.add_resources([wag.new_file('Assets.xcassets')])
app.add_dependency(wa)
wembed = app.new_copy_files_build_phase('Embed Watch Content')
wembed.dst_subfolder_spec = '16'
wembed.dst_path = '$(CONTENTS_FOLDER_PATH)/Watch'
wbf = wembed.add_file_reference(wa.product_reference, true)
wbf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

end

# the copy phases must run before the Flutter scripts that strip and sign
(with_watch ? [embed, wembed] : [embed]).each do |ph|
  app.build_phases.delete(ph)
  i = app.build_phases.index { |p| p.respond_to?(:name) && p.name.to_s.include?('Thin Binary') } || app.build_phases.length
  app.build_phases.insert(i, ph)
end

# the name under the icon follows the phone: Arabic on an Arabic phone, English on every other, and
# there the reasons for the permissions are in English too. A failure here leaves the app as it was.
begin
  en = {
    'CFBundleDisplayName' => 'Tibyan Quran',
    'NSMicrophoneUsageDescription' => 'The microphone is used to listen to your recitation from memory and correct mistakes.',
    'NSCameraUsageDescription' => 'The camera is used to read the code printed on Majlis certificates to verify them.',
    'NSSpeechRecognitionUsageDescription' => 'Speech recognition is used to follow your recitation while you recite from memory.',
    'NSLocationWhenInUseUsageDescription' => 'Your location is used to calculate prayer times and the qibla direction.',
    'NSLocationAlwaysAndWhenInUseUsageDescription' => 'Your location is used to calculate prayer times and the qibla direction.',
    'NSLocationAlwaysUsageDescription' => 'Your location is used to calculate prayer times and the qibla direction.',
    'NSPhotoLibraryUsageDescription' => 'Your photos are used when you choose a picture for your account in Durar.',
    'NSMotionUsageDescription' => 'The phone\'s movement is used to open the page for reporting a fault when you shake it.',
    'NSPhotoLibraryAddUsageDescription' => 'The Quran clip you make in the app is saved to your photos.',
  }
  ar = { 'CFBundleDisplayName' => 'تبيان القرآن' }
  runner = proj.main_group['Runner'] or raise('no Runner group')
  vg = runner.new_variant_group('InfoPlist.strings')
  { 'en' => en, 'ar' => ar }.each do |lang, pairs|
    FileUtils.mkdir_p("ios/Runner/#{lang}.lproj")
    File.write("ios/Runner/#{lang}.lproj/InfoPlist.strings", pairs.map { |k, v| "\"#{k}\" = \"#{v}\";\n" }.join)
    ref = vg.new_reference("#{lang}.lproj/InfoPlist.strings")
    ref.name = lang
  end
  app.resources_build_phase.add_file_reference(vg)
  proj.root_object.known_regions = (proj.root_object.known_regions + %w[en ar]).uniq
  puts 'name under the icon: ar, en'
rescue StandardError => e
  puts "name under the icon not set by language: #{e.class} #{e.message}"
end

# what is said to Siri, in both languages. A failure here leaves the app as it was.
begin
  runner = proj.main_group['Runner'] or raise('no Runner group')
  app_ = '${applicationName}'
  say = [
    ["Play ${surah} in #{app_}", "شغّل ${surah} في #{app_}"],
    ["Play surah ${surah} in #{app_}", "شغّل سورة ${surah} في #{app_}"],
    ["Recite ${surah} in #{app_}", "اقرأ ${surah} في #{app_}"],
    ["Recite surah ${surah} in #{app_}", "اقرأ سورة ${surah} في #{app_}"],
    ["Play surah ${surah} #{app_}", "شغّل سورة ${surah} من #{app_}"],
    ["Play a surah in #{app_}", "شغّل سورة في #{app_}"],
    ["Continue in #{app_}", "أكمل التلاوة في #{app_}"],
    ["Play #{app_}", "شغّل #{app_}"],
    ["Continue the Quran in #{app_}", "شغّل القرآن في #{app_}"],
  ]
  words = [
    ['Surah', 'السورة'], ['Play a surah', 'شغّل سورة'], ['Continue the Quran', 'أكمل من حيث وقفت'],
    ['Recites the surah you name, with the reciter you chose.', 'تُتلى السورة التي تسمّيها بصوت القارئ الذي اخترته.'],
    ['Recites from where you stopped.', 'تُكمل التلاوة من حيث وقفت.'],
  ]
  { 'AppShortcuts.strings' => say, 'Localizable.strings' => words }.each do |file, pairs|
    g = runner.new_variant_group(file)
    %w[en ar].each_with_index do |lang, i|
      FileUtils.mkdir_p("ios/Runner/#{lang}.lproj")
      File.write("ios/Runner/#{lang}.lproj/#{file}", pairs.map { |p| "\"#{p[0]}\" = \"#{p[i]}\";\n" }.join)
      ref = g.new_reference("#{lang}.lproj/#{file}")
      ref.name = lang
    end
    app.resources_build_phase.add_file_reference(g)
  end
  puts 'words of Siri: ar, en'
rescue StandardError => e
  puts "words of Siri not set: #{e.class} #{e.message}"
end

proj.save
puts with_watch ? 'added TibyanWidgets and TibyanWatch' : 'added TibyanWidgets'
