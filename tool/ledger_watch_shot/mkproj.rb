# A project with the watch app alone, to run it in the watch simulator and take its real picture for the store.
require 'xcodeproj'
require 'fileutils'
FileUtils.mkdir_p('W/LedgerWatch')
FileUtils.cp('app/tool/ios_watch/LedgerWatchApp.swift', 'W/LedgerWatch/')
proj = Xcodeproj::Project.new('W/LedgerWatch.xcodeproj')
wa = proj.new_target(:application, 'LedgerWatch', :watchos, '10.0')
g = proj.main_group.new_group('LedgerWatch', 'LedgerWatch')
wa.add_file_references([g.new_file('LedgerWatchApp.swift')])
wa.build_configurations.each do |c|
  s = c.build_settings
  s['SWIFT_VERSION'] = '5.0'
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.abualathari.smartLedger.watchkitapp'
  s['PRODUCT_NAME'] = 'LedgerWatch'
  s['SDKROOT'] = 'watchos'
  s['SUPPORTED_PLATFORMS'] = 'watchos watchsimulator'
  s['WATCHOS_DEPLOYMENT_TARGET'] = '10.0'
  s['TARGETED_DEVICE_FAMILY'] = '4'
  s['GENERATE_INFOPLIST_FILE'] = 'YES'
  s['MARKETING_VERSION'] = '1.1'
  s['CURRENT_PROJECT_VERSION'] = '1'
  s['INFOPLIST_KEY_CFBundleDisplayName'] = 'دفتر الحسابات'
  s['INFOPLIST_KEY_WKApplication'] = 'YES'
  s['INFOPLIST_KEY_WKCompanionAppBundleIdentifier'] = 'com.abualathari.smartLedger'
  s['INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp'] = 'YES'
  s['INFOPLIST_KEY_CFBundleDevelopmentRegion'] = 'ar'
  s['CODE_SIGNING_ALLOWED'] = 'NO'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks']
end
proj.save
puts 'project made'
