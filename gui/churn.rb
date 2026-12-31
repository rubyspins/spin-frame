# Makes and releases many widgets, windows and timers, which must not pile up in memory.
require "spin_frame"
include SpinFrame

def memory = File.read("/proc/self/statm").split[1].to_i * 4 / 1024

SpinFrame.run("org.rubyspins.Churn") do
  column = Column.new
  window = Window.new("Churn", column).show
  rounds = 0
  before = 0
  fill = lambda do
    column.clear
    40.times { |number| column.add(Row.new(Label.new("Row #{number}"), Button.new("Go") { window.show }, Entry.new("text"))) }
    Window.new("Other", Label.new("x")).show.close
    rounds += 1
    before = memory if rounds == 40
    if rounds < 160
      SpinFrame.after(1) { fill.call }
    else
      puts "grew less than 24 MB: #{memory - before < 24}"
      warn "from #{before} to #{memory} MB" if ENV["VERBOSE"]
      window.close
    end
  end
  fill.call
end
