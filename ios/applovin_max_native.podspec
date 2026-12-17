Pod::Spec.new do |s|
  s.name             = 'applovin_max_native'
  s.version          = '1.0.0'
  s.summary          = 'Lightweight native Flutter plugin wrapping AppLovin MAX SDK.'
  s.homepage         = 'https://github.com/SuTV/applovin_max_native'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'SuTV' => 'sutv.app@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'applovin_max_native/Sources/applovin_max_native/**/*.swift'
  s.resource_bundles = {
    'applovin_max_native_privacy' => ['applovin_max_native/Sources/applovin_max_native/PrivacyInfo.xcprivacy']
  }
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.9'
  s.static_framework = true
  s.dependency 'Flutter'
  s.dependency 'AppLovinSDK', '13.6.3'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386'
  }
end
