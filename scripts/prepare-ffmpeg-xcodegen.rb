#!/usr/bin/env ruby
require "fileutils"
require "pathname"
require "yaml"

unless ARGV.length == 3
  abort "Usage: prepare-ffmpeg-xcodegen.rb <project.yml> <local-package-directory> <output-spec.yml>"
end

source_path, package_path, output_path = ARGV
package_path = File.expand_path(package_path)
package_manifest = File.join(package_path, "Package.swift")

abort "FFmpegKitNext Package.swift was not found at #{package_manifest}" unless File.file?(package_manifest)
abort "FFmpegKitNext package does not contain its wrapper XCFramework" unless Dir.exist?(File.join(package_path, "ffmpegkit.xcframework"))

spec = YAML.load_file(source_path)
packages = spec["packages"] ||= {}
spec_directory = File.dirname(File.expand_path(output_path))
package_reference = Pathname.new(package_path).relative_path_from(Pathname.new(spec_directory)).to_s
packages["FFmpegKitNext"] = { "path" => package_reference }

target = spec.fetch("targets").fetch("VANTAStudio")
dependencies = target["dependencies"] ||= []
unless dependencies.any? { |dependency| dependency.is_a?(Hash) && dependency["package"] == "FFmpegKitNext" }
  dependencies << {
    "package" => "FFmpegKitNext",
    "product" => "ffmpeg-kit"
  }
end

FileUtils.mkdir_p(spec_directory)
File.write(output_path, spec.to_yaml)
puts "Generated FFmpeg-enabled XcodeGen spec at #{output_path}"
