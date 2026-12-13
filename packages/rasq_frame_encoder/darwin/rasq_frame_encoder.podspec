Pod::Spec.new do |s|
  s.name             = 'rasq_frame_encoder'
  s.version          = '0.1.0'
  s.summary          = 'RASQ: RGBA frames to H.264 mp4 with AVAssetWriter (VideoToolbox).'
  s.homepage         = 'https://rasq.io'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'RASQ' => 'dev@rasq.io' }
  s.source           = { :path => '.' }
  s.source_files     = 'rasq_frame_encoder/Sources/rasq_frame_encoder/**/*.swift'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '12.0'
  s.frameworks = 'AVFoundation', 'CoreVideo', 'Accelerate'
  s.swift_version = '5.0'
end
