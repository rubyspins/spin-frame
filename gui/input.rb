# frozen_string_literal: true

# A mouse and a keyboard, moved by xdotool.
require "spin_frame"
include SpinFrame

pressed = []
keys = []
moves = 0
sizes = []

SpinFrame.run("org.rubyspins.Input") do
  canvas = Canvas.new(200, 100) { |paint| sizes << [paint.width, paint.height] }
  canvas.on_press { |across, down| pressed << [across.round, down.round] }
  canvas.on_move { moves += 1 }
  entry = Entry.new
  entry.on_enter { |text| keys << "entered #{text}" }
  window = Window.new("Input", Column.new(canvas, entry, gap: 0), resizable: false)
  window.on_key do |key|
    keys << "#{key.name} #{key.ctrl}"
    key.name == "x"
  end
  window.on_close do
    keys << "close"
    :stay
  end
  window.show

  Thread.new do
    sleep 1
    system("id=$(xdotool search --name '^Input$' | tail -1); at=\"--window $id\"
      xdotool mousemove $at 40 90 mousemove $at 60 80 click 1 windowfocus $id
      xdotool mousemove $at 100 150 click 1 key a key x key Return key ctrl+q", out: File::NULL, err: File::NULL)
    sleep 0.5
    SpinFrame.later do
      puts "typed: #{entry.text}"
      SpinFrame::Gtk.gtk_window_close(window.handle)
      SpinFrame.after(100) do
        puts "stayed: #{!window.gone?}"
        window.fullscreen = true
        window.fullscreen = false
        SpinFrame.quit
      end
    end
  end
end
puts "pressed: #{pressed.length} moved: #{moves > 0} drawn: #{sizes.first.inspect}"
puts keys
