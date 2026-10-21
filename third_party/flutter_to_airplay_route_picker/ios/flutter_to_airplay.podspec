Pod::Spec.new do |s|
  s.name             = 'flutter_to_airplay'
  s.version          = '2.1.0'
  s.summary          = 'Danbo minimal AVRoutePickerView plugin.'
  s.description      = 'A reviewed route picker-only fork without an AVPlayer or analytics dependencies.'
  s.homepage         = 'https://github.com/MrJai/flutter_to_airplay'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Danbo' => 'noreply@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version    = '5.0'
end
