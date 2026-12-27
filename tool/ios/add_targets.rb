# Puts the widgets and the Watch app into ios/Runner.xcodeproj. Safe to run again: what is there stays.
#   GEM_HOME=/opt/homebrew/Cellar/cocoapods/1.16.2_2/libexec /opt/homebrew/opt/ruby/bin/ruby tool/ios/add_targets.rb
require 'xcodeproj'
root = File.expand_path('../../ios', __dir__)
project = Xcodeproj::Project.open(File.join(root, 'Runner.xcodeproj'))
runner = project.targets.find { |t| t.name == 'Runner' }
widgets = project.targets.find { |t| t.name == 'SpotterLiveActivity' }
TEAM = 'QJ8YWCRWY5'
APP = 'com.hassan.spotter'

group = lambda do |path|
  path.split('/').inject(project.main_group) { |g, part| g.children.find { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) && (c.path || c.name) == part } || g.new_group(part, part) }
end
file = lambda do |path|
  g = group.call(File.dirname(path))
  g.files.find { |f| f.path == File.basename(path) } || g.new_file(File.basename(path))
end
source = lambda { |target, path| target.add_file_references([file.call(path)]) unless target.source_build_phase.files.any? { |f| f.file_ref == file.call(path) } }

privacy = file.call('Runner/PrivacyInfo.xcprivacy')
runner.resources_build_phase.add_file_reference(privacy) unless runner.resources_build_phase.files.any? { |f| f.file_ref == privacy }
%w[Runner/WidgetBridge.swift Runner/WatchBridge.swift Shared/SpotterWidgetData.swift].each { |f| source.call(runner, f) }
%w[SpotterLiveActivity/HomeWidgets.swift Shared/SpotterWidgetData.swift].each { |f| source.call(widgets, f) }
widgets.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'SpotterLiveActivity/SpotterLiveActivity.entitlements' }
file.call('SpotterLiveActivity/SpotterLiveActivity.entitlements')

make = lambda do |name, type, id, sources, extra|
  target = project.targets.find { |t| t.name == name }
  unless target
    target = project.new_target(type, name, :watchos, '10.0', nil, :swift)
    target.frameworks_build_phase.clear
  end
  sources.each { |f| source.call(target, f) }
  %w[Info.plist].each { |f| file.call("#{name}/#{f}") }
  file.call("#{name}/#{name}.entitlements")
  target.build_configurations.each do |c|
    base = runner.build_configurations.find { |r| r.name == c.name }
    c.base_configuration_reference = base.base_configuration_reference
    c.build_settings = {
      'CLANG_ENABLE_MODULES' => 'YES', 'CODE_SIGN_STYLE' => 'Automatic', 'CODE_SIGN_ENTITLEMENTS' => "#{name}/#{name}.entitlements",
      'CURRENT_PROJECT_VERSION' => '$(FLUTTER_BUILD_NUMBER)', 'DEVELOPMENT_TEAM' => TEAM, 'GENERATE_INFOPLIST_FILE' => 'NO', 'INFOPLIST_FILE' => "#{name}/Info.plist",
      'PRODUCT_BUNDLE_IDENTIFIER' => id, 'PRODUCT_NAME' => '$(TARGET_NAME)', 'SDKROOT' => 'watchos', 'SUPPORTED_PLATFORMS' => 'watchos watchsimulator', 'SKIP_INSTALL' => 'YES',
      'SWIFT_VERSION' => '5.0', 'SWIFT_EMIT_LOC_STRINGS' => 'YES', 'TARGETED_DEVICE_FAMILY' => '4', 'WATCHOS_DEPLOYMENT_TARGET' => '10.0',
      'SWIFT_OPTIMIZATION_LEVEL' => c.name == 'Debug' ? '-Onone' : '-O',
    }.merge(extra)
  end
  target
end

embed = lambda do |host, name, dst, path, product|
  phase = host.copy_files_build_phases.find { |b| b.name == name }
  unless phase
    phase = host.new_copy_files_build_phase(name)
    phase.symbol_dst_subfolder_spec = dst
    phase.dst_path = path
  end
  phase.add_file_reference(product.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] } unless phase.files.any? { |f| f.file_ref == product.product_reference }
  host.add_dependency(product) unless host.dependencies.any? { |d| d.target == product }
  phase
end

core = %w[Messages Deck Heart CardioRun].map { |f| "SpotterWatchApp/Core/#{f}.swift" }
app = Dir[File.join(root, 'SpotterWatchApp/App/*.swift')].sort.map { |f| f.delete_prefix("#{root}/") }
face = make.call('SpotterWatchWidgets', :app_extension, "#{APP}.watchkitapp.widgets", %w[SpotterWatchWidgets/SpotterWatchWidgets.swift Shared/SpotterWidgetData.swift],
                 'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])
watch = make.call('SpotterWatchApp', :application, "#{APP}.watchkitapp", core + app + ['Shared/SpotterWidgetData.swift'],
                  'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon', 'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'])
assets = file.call('SpotterWatchApp/Assets.xcassets')
watch.resources_build_phase.add_file_reference(assets) unless watch.resources_build_phase.files.any? { |f| f.file_ref == assets }
embed.call(watch, 'Embed Foundation Extensions', :plug_ins, '', face)
phase = embed.call(runner, 'Embed Watch Content', :products_directory, '$(CONTENTS_FOLDER_PATH)/Watch', watch)
# Before "Thin Binary", which reads the finished bundle.
thin = runner.build_phases.find { |b| b.display_name == 'Thin Binary' }
runner.build_phases.move(phase, runner.build_phases.index(thin)) if thin && runner.build_phases.index(phase) > runner.build_phases.index(thin)
project.save
