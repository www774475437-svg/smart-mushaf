# Makes tv/TibyanTV.xcodeproj: a tvOS app with the same bundle id as the phone app (one purchase on all devices).
require 'xcodeproj'
dir = 'tv'
proj = Xcodeproj::Project.new("#{dir}/TibyanTV.xcodeproj")
t = proj.new_target(:application, 'TibyanTV', :tvos, '17.0')
g = proj.main_group.new_group('TibyanTV', 'TibyanTV')
t.add_file_references([g.new_reference('TibyanTV.swift')])
t.add_resources([g.new_reference('Assets.xcassets')])
t.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.abualathari.smartMushaf'
  s['PRODUCT_NAME'] = 'TibyanTV'
  s['INFOPLIST_FILE'] = 'TibyanTV/Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['SWIFT_VERSION'] = '5.0'
  s['TVOS_DEPLOYMENT_TARGET'] = '17.0'
  s['TARGETED_DEVICE_FAMILY'] = '3'
  s['SDKROOT'] = 'appletvos'
  s['ASSETCATALOG_COMPILER_APPICON_NAME'] = 'App Icon & Top Shelf Image'
  s['MARKETING_VERSION'] = ENV['TV_VER'] || '1.0.2'
  s['CURRENT_PROJECT_VERSION'] = ENV['TV_BUILD'] || '1'
  s['CODE_SIGN_STYLE'] = 'Manual'
  s['DEVELOPMENT_TEAM'] = ENV['APPLE_TEAM_ID'] || ''
  s['ENABLE_BITCODE'] = 'NO'
end
proj.save
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(t)
scheme.set_launch_target(t)
scheme.save_as(proj.path, 'TibyanTV', true)
puts 'tv project made'
