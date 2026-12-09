# Makes watchshots/TibyanWatchShots.xcodeproj: the watch app alone, only to take its store pictures on the simulator.
require 'xcodeproj'
proj = Xcodeproj::Project.new('watchshots/TibyanWatchShots.xcodeproj')
t = proj.new_target(:application, 'TibyanWatch', :watchos, '10.0')
g = proj.main_group.new_group('TibyanWatch', 'TibyanWatch')
t.add_file_references([g.new_reference('TibyanWatchApp.swift')])
t.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.abualathari.smartMushaf.watchkitapp'
  s['PRODUCT_NAME'] = 'TibyanWatch'
  s['GENERATE_INFOPLIST_FILE'] = 'YES'
  s['INFOPLIST_KEY_CFBundleDisplayName'] = 'تبيان القرآن'
  s['INFOPLIST_KEY_WKApplication'] = 'YES'
  s['INFOPLIST_KEY_WKWatchOnly'] = 'YES'
  s['SWIFT_VERSION'] = '5.0'
  s['WATCHOS_DEPLOYMENT_TARGET'] = '10.0'
  s['TARGETED_DEVICE_FAMILY'] = '4'
  s['SDKROOT'] = 'watchos'
  s['CODE_SIGNING_ALLOWED'] = 'NO'
end
proj.save
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(t)
scheme.set_launch_target(t)
scheme.save_as(proj.path, 'TibyanWatch', true)
puts 'watch project made'
