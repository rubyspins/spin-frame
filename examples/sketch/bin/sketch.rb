# frozen_string_literal: true

# Draw with the mouse: press to put a dot, choose its color and size, name the drawing.
# Ctrl+Z takes the last dot back, Escape closes.
require "spin_frame"
include SpinFrame

COLORS = { "Red" => "#c9302c", "Green" => "#2e8b57", "Blue" => "#2b6cb0" }.freeze
Dot = Data.define(:across, :down, :radius, :color)

SpinFrame.run("org.rubyspins.Sketch") do
  dots = []
  count = Label.new("Press on the paper").grow(down: false).left
  color = Select.new(COLORS.keys).align(down: :center)
  size = Slider.new(4..40, value: 16).grow(down: false)

  paper = Canvas.new(420, 260) do |paint|
    paint.color("#ffffff").clear
    dots.each { |dot| paint.color(dot.color, solid: 0.8).circle(dot.across, dot.down, dot.radius) }
  end

  change = lambda do
    count.text = "#{dots.length} dots"
    paper.redraw
  end
  paper.grow.on_press do |across, down|
    dots << Dot.new(across:, down:, radius: size.value, color: COLORS.fetch(color.value))
    change.call
  end

  clear = Button.new("Clear") do
    dots.clear
    change.call
  end
  window = Window.new("Sketch", nil, width: 480, height: 400)
  name = Entry.new(hint: "Name of the drawing").on_change { |text| window.title = text.empty? ? "Sketch" : text }

  window.content = Column.new(name, paper, Row.new(color, size), Row.new(count, clear)).margin(12)
  window.on_key do |key|
    window.close if key.name == "Escape"
    next false unless key.ctrl && key.name == "z"

    dots.pop
    change.call
    true
  end
  window.show
end
