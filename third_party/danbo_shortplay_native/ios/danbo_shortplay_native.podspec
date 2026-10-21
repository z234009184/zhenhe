Pod::Spec.new do |s|
  s.name = 'danbo_shortplay_native'
  s.version = '0.0.1'
  s.summary = 'Danbo 独立短剧原生验证桥'
  s.homepage = 'https://github.com/z234009184/shortplay'
  s.license = { :type => 'Proprietary' }
  s.author = 'Danbo'
  s.source = { :path => '.' }
  s.source_files = 'Classes/**/*.{h,hpp,m,mm,cpp}'
  s.public_header_files = 'Classes/DanboShortplayNativePlugin.h'
  s.resource_bundles = { 'danbo_shortplay_native_privacy' => ['Resources/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.vendored_frameworks = 'Frameworks/ShortplayCrypto.xcframework'
  s.static_framework = true
  s.frameworks = 'AVFoundation', 'CoreVideo', 'QuartzCore', 'Network'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'HEADER_SEARCH_PATHS' => '$(inherited) "$(PODS_TARGET_SRCROOT)/Frameworks/ShortplayCrypto.xcframework/ios-arm64/Headers"' }
end
