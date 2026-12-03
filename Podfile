platform :ios, '16.0'

use_frameworks!
inhibit_all_warnings!

target 'VANTAStudio' do
  if ENV['ONNXRUNTIME_PODS_DIR']
    ort_pods = ENV.fetch('ONNXRUNTIME_PODS_DIR')
    pod 'onnxruntime-objc', :path => File.join(ort_pods, 'onnxruntime-objc')
    pod 'onnxruntime-c', :path => File.join(ort_pods, 'onnxruntime-c')
  else
    pod 'onnxruntime-objc', '1.24.2'
  end

  target 'VANTAStudioTests' do
    inherit! :search_paths
  end
end
