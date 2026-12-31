# frozen_string_literal: true

# A live picture of every window above the bottom edge of the screen. Click one to go to it.
# For Hyprland, and Spinel only.
require "spin_frame/hyprland"
require "spin_frame/panels"
require "spin_frame/pictures"
include SpinFrame

def fill(row, hyprland)
  row.clear
  hyprland.windows.each do |window|
    picture = WindowPicture.new(200)
    if picture.follow(window.id)
      row.add(Button.new(picture) { hyprland.focus(window) }.align(down: :center))
    else
      picture.release
    end
  end
end

SpinFrame.run("org.rubyspins.Switcher") do
  hyprland = Hyprland.new
  SpinFrame.style("window { background: alpha(black, 0.6); border-radius: 12px; }")
  row = Row.new(gap: 6)
  fill(row, hyprland)
  panel = Panel.new("spin-frame-switcher", row, edges: [:bottom], margin: 12).show

  SpinFrame.watch(hyprland.events) do
    names = hyprland.read_events.map(&:name)
    if names.include?("openwindow") || names.include?("closewindow")
      fill(row, hyprland)
      panel.fit
    end
  rescue EOFError
    SpinFrame.quit
  end
end
