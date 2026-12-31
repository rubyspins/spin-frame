require_relative "lib/spin_frame/version"

Gem::Specification.new do |spec|
  spec.name = "spin-frame"
  spec.version = SpinFrame::VERSION
  spec.authors = ["Ruby Spins contributors"]
  spec.summary = "Desktop apps for Linux in Ruby: windows, widgets and drawing with GTK 4"
  spec.description = "Windows, widgets, layout, drawing and timers on CRuby and Spinel native binaries, " \
                     "with optional bars and docks for Wayland and a client for Hyprland."
  spec.license = "MIT"
  spec.homepage = "https://github.com/rubyspins/spin-frame"
  spec.metadata = {
    "changelog_uri" => "https://github.com/rubyspins/spin-frame/blob/main/CHANGELOG.md",
    "source_code_uri" => "https://github.com/rubyspins/spin-frame",
    "rubygems_mfa_required" => "true"
  }
  spec.required_ruby_version = ">= 3.4"

  # Explicit file list works before the first git commit and ships both require spellings.
  spec.files = [
    "CHANGELOG.md",
    "LICENSE",
    "README.md",
    "spin.toml",
    "spin-frame.rb",
    "spin_frame.rb",
    *Dir.glob("{lib,spin_frame}/**/*.rb", base: __dir__).sort,
    *Dir.glob("native/**/*.h", base: __dir__).sort,
    *Dir.glob("sig/**/*.rbs", base: __dir__).sort
  ].uniq
  spec.require_paths = ["lib"]
  # Calls GTK on CRuby. It comes with Ruby.
  spec.add_dependency "fiddle", ">= 1.1", "< 2"
  # rbs -I sig validate checks the signatures in sig/ (bin/verify runs it).
  spec.add_development_dependency "rbs", ">= 3.4", "< 5"
end
