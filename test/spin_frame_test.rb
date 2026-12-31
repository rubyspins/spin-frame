require "spin_frame"
require "spin_frame/hyprland"
require "tmpdir"

# Windows need a screen, so gui/ tests them. Without one, they are refused and not crashed on.
[-> { SpinFrame::Label.new("x") }, -> { SpinFrame.after(1) { nil } }, -> { SpinFrame.later { nil } }].each do |call|
  call.call
rescue SpinFrame::Error => e
  puts e.message
end
begin
  SpinFrame.run("notes") { nil }
rescue ArgumentError => e
  puts e.message
end
puts "running: #{SpinFrame.running?}"

lines = SpinFrame::Lines.new
p lines.add("one\ntw")
p lines.add("o\n\nthree")
p lines.add("\n")
# A letter cut in two by the socket, as bytes without an encoding
cut = "openwindow>>Привіт 日本\n".b
p lines.add(cut.byteslice(0, 17))
whole = lines.add(cut.byteslice(17, 99)).first
puts "#{whole.encoding} #{SpinFrame::Hyprland::Event.parse(whole).data == "Привіт 日本"}"

event = SpinFrame::Hyprland::Event.parse("windowtitlev2>>a1,x >> y")
puts "#{event.name} | #{event.data}"
puts SpinFrame::Hyprland::Event.parse("configreloaded").data.inspect
puts "no workspace: #{SpinFrame::Hyprland.parse_windows('[{"address":"0x1","stableId":"a"}]').first.workspace_id}"
begin
  SpinFrame::Hyprland.new("/nowhere").windows
rescue SpinFrame::Hyprland::NotRunning => e
  puts e.message
end

def client(address, id, app_id)
  %({"address":"#{address}","stableId":"#{id}","class":"#{app_id}","title":"Привіт","workspace":{"id":-99,"name":"special:minimized"}})
end

# A stand-in for Hyprland: answers one request on one socket, and tells events
# on the other.
def answer(server, text)
  Thread.new do
    socket = server.accept
    puts "asked: #{socket.readpartial(200)}"
    socket.write(text)
    socket.close
  end
end

Dir.mktmpdir do |folder|
  requests = UNIXServer.new("#{folder}/.socket.sock")
  told = UNIXServer.new("#{folder}/.socket2.sock")
  hyprland = SpinFrame::Hyprland.new(folder)

  thread = answer(requests, "[#{client("0xb", "1800000b", "foot")},#{client("0xa", "18000002", "emacs")}]")
  windows = hyprland.windows
  thread.join
  windows.each { |window| puts [window.address, window.id, window.app_id, window.title, window.workspace_id, window.workspace_name].join(" ") }

  thread = answer(requests, "{}")
  puts "active: #{hyprland.active_address.inspect}"
  thread.join

  thread = answer(requests, "ok")
  hyprland.focus(windows.first)
  thread.join

  thread = answer(requests, "no such dispatcher\n")
  begin
    hyprland.dispatch("nonsense")
  rescue SpinFrame::Hyprland::Refused => e
    puts "refused: #{e.message}"
  end
  thread.join

  hyprland.events
  socket = told.accept
  socket.write("openwindow>>b,1,foot,foot\nclosewin")
  socket.flush
  puts hyprland.read_events.map(&:name).join(",")
  socket.write("dow>>b\n")
  socket.close
  puts hyprland.read_events.map(&:name).join(",")
  begin
    hyprland.read_events
  rescue EOFError
    puts "Hyprland is gone"
  end
end
