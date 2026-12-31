# A bar and an overlay, which need a Wayland desktop with layer-shell.
require "spin_frame/panels"
include SpinFrame

begin
  Panel.new("early", edges: [:top])
rescue SpinFrame::Error => e
  puts e.message
end
SpinFrame.run("org.rubyspins.Panel") do
  SpinFrame.style("window { background: #204060; color: white; }")
  bar = Panel.new("bar", Label.new("spin-frame bar 日本"), edges: %i[left right top], reserve: true).show
  overlay = Panel.new("over", Button.new("Dock"), edges: %i[bottom right], layer: :overlay, margin: 20, keyboard: true).show
  begin
    Panel.new("bad", edges: [:middle])
  rescue ArgumentError => e
    puts "refused: #{e.message}"
  end
  SpinFrame.after(ENV.fetch("SHOW_FOR", "500").to_i) do
    overlay.fit.close
    puts "closed: #{overlay.gone?} #{bar.gone?}"
    bar.close
  end
end
