# Opens a real window, uses every widget as a user and a program would, and prints what happens.
# bin/gui runs it on CRuby and Spinel on a screen that nobody sees, and compares.
require "spin_frame"
require "tmpdir"
include SpinFrame

def refusal
  yield
  "missed"
rescue StandardError => e
  "#{e.class}: #{e.message}"
end

puts "outside: #{refusal { Label.new("x") }}"
puts "bad id: #{refusal { SpinFrame.run("notes") { nil } }}"

said = []
kept = nil
running = Thread.new { sleep }

SpinFrame.run("org.rubyspins.Widgets") do
  SpinFrame.style(".red { color: red; }")
  label = Label.new("Привіт, 日本").left.selectable.style("red")
  puts "label: #{label.text}"
  label.text = "nul\0 and \xFF".b
  puts "cleaned: #{label.text} #{label.text.encoding}"

  entry = Entry.new("a", hint: "Name").on_change { |text| said << "entry #{text}" }.on_enter { |text| said << "enter #{text}" }
  entry.text = "наступний"
  area = TextArea.new("one\nдва").on_change { |text| said << "area #{text.lines.length}" }
  puts "area: #{area.text.inspect} #{area.text.encoding}"
  area.text = "three"
  box = Checkbox.new("Yes") { |yes| said << "check #{yes}" }
  box.checked = true
  select = Select.new(%w[red green блакитний]) { |value| said << "select #{value}" }
  select.index = 2
  puts "select: #{select.index} #{select.value} #{refusal { select.index = 3 }}"
  puts "empty select: #{Select.new([]).value.inspect}"
  slider = Slider.new(0..10, value: 3, step: 0.5) { |number| said << "slider #{number}" }
  slider.value = 7.5
  slider.value = 99
  progress = Progress.new(0.5)
  progress.value = 7
  puts "slider range: #{refusal { Slider.new(5..5) }}"
  button = Button.new("Press") { said << "pressed" }
  button.press
  button.enabled = false
  puts "enabled: #{button.enabled?} visible: #{button.visible?}"
  button.visible = false
  button.tooltip = "Підказка"
  button.unstyle("red").focus
  puts "hidden: #{button.visible?} #{button.gone?}"
  puts "image: #{refusal { Image.new("/nowhere.png") }}"

  row = Row.new(entry, box, Icon.new("document-save"))
  column = Column.new(label, row, Scroll.new(area).size(200, 60), select, slider, progress, button).margin(12)
  painted = 0
  canvas = Canvas.new(120, 60) do |paint|
    painted += 1
    kept = paint
    paint.color("#fff").clear.color("#c00").rect(10, 10, 40, 30).circle(90, 30, 20, line: 3)
    paint.color("#00c", solid: 0.5).line([0, 0], [60, 30], [120, 0], width: 2).text("Так 日本", 10, 10, font: "Sans Bold 12")
  end
  column.add(canvas)
  window = Window.new("Widgets", column, width: 320)
  window.on_key { |key| said << key.name }
  window.show

  row.remove(box)
  puts "removed: #{row.children.length} #{box.checked?} #{refusal { row.remove(box) }}"
  row.add(box)
  gone = Label.new("gone")
  gone.release
  puts "gone: #{gone.gone?} #{refusal { gone.text }}"
  puts "gone in a window: #{refusal { Window.new("Never", gone) }}"
  Column.new(Label.new("a"), Label.new("b")).clear.release

  Thread.new do
    said << "thread: #{refusal { label.text }}"
    SpinFrame.later { said << "later on the right thread #{label.gone?}" }
  end

  reader, writer = IO.pipe
  watching = SpinFrame.watch(reader) do
    said << "pipe #{reader.readpartial(10)}"
    watching.stop
  end
  writer.write("hi")
  ticks = 0
  ticking = SpinFrame.every(20) do
    ticks += 1
    ticking.stop if ticks == 3
  end
  never = SpinFrame.after(50) { said << "never" }
  never.stop
  never.stop

  SpinFrame.after(600) do
    puts "ticks: #{ticks} painted: #{painted > 0} late paint: #{refusal { kept.rect(0, 0, 1, 1) }}"
    second = Window.new("Second", Label.new("2")).on_close { :stay }.show
    second.close
    puts "second: #{second.gone?} #{refusal { second.title = "x" }}"
    window.close
    puts "closed: #{label.gone?} #{canvas.gone?}"
  end
end
running.kill
puts "running: #{SpinFrame.running?}"
puts said.sort

# A second run in one process, and an error in a block
def failing
  SpinFrame.run("org.rubyspins.Again") do
    Window.new("x").show
    SpinFrame.after(20) { raise ArgumentError, "mine" }
  end
end
2.times { |number| puts "error #{number}: #{refusal { failing }}" }
puts "error at start: #{refusal { SpinFrame.run("org.rubyspins.Again") { raise ArgumentError, "early" } }}"
SpinFrame.run("org.rubyspins.Again") { SpinFrame.after(20) { SpinFrame.quit } && Window.new("quit").show }
puts "quit: #{SpinFrame.running?}"
SpinFrame.run("org.rubyspins.Empty") { nil }
puts "no window: ended"
