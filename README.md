# spin-frame

Desktop apps for Linux in Ruby: windows, widgets and drawing with GTK 4. The same code runs on
CRuby and compiles to one native binary with [Spinel](https://github.com/rubyspins/spinel).

```ruby
require "spin_frame"
include SpinFrame

SpinFrame.run("org.example.Hello") do
  hello = Label.new("Who are you?")
  name = Entry.new(hint: "Your name")
  greet = Button.new("Greet") { hello.text = "Hello, #{name.text}!" }

  Window.new("Hello", Column.new(name, greet, hello).margin(12), width: 320).show
end
```

<img src="https://raw.githubusercontent.com/rubyspins/spin-frame/main/docs/sketch.png" alt="The sketch example: a drawing area, a color list, a slider and a button" width="360">

[`examples/sketch`](examples/sketch/bin/sketch.rb), 50 lines.

## Install

GTK 4.6 or later has to be there: `apt install libgtk-4-1` on Debian and Ubuntu, `gtk4` on Fedora
and Arch. To compile with Spinel, install its headers too (`libgtk-4-dev`, `gtk4-devel`).

```sh
bundle add spin-frame                                            # CRuby
spin add spin-frame --git https://github.com/rubyspins/spin-frame   # Spinel
```

## Widgets

| Class | What it is |
| --- | --- |
| `Window` | A window: `title=`, `content=`, `show`, `close`, `fullscreen=`, `on_close`, `on_key` |
| `Row`, `Column` | Widgets beside or below each other: `add`, `remove`, `clear`, `gap:` |
| `Scroll` | Bars around something larger than its room |
| `Label` | Text: `text=`, `left`, `selectable` |
| `Button` | `Button.new("Save") { ... }`, with a text or a widget on it |
| `Entry`, `TextArea` | One line or many to type: `text`, `on_change`, and for `Entry` `on_enter`, `hint:`, `secret:` |
| `Checkbox`, `Select`, `Slider` | `checked?`, `value`, `value`; the block is called on each change |
| `Progress`, `Image`, `Icon` | A bar from 0.0 to 1.0, a file, an icon of the desktop |
| `Canvas` | An area to draw on, with `on_press` and `on_move` for the mouse |

Every widget has `visible=`, `enabled=`, `tooltip=`, `focus`, and these, which can be chained:
`grow`, `align`, `size`, `margin`, `style`. `SpinFrame.style` takes GTK's CSS.

```ruby
SpinFrame.style(".loud { color: #c9302c; font-weight: bold; }")
Label.new("Careful").style("loud").align(across: :start)
```

A widget is gone once its window closes or `release` is called, and using it raises `GoneError`.
`clear` releases what it takes out of a row or column.

### Drawing

The block draws the whole canvas each time it is needed. `redraw` asks for that.

```ruby
clock = Canvas.new(200, 200) do |paint|
  paint.color("#ffffff").clear
  paint.color("#204060").circle(100, 100, 90, line: 4)
  paint.text(Time.now.strftime("%H:%M:%S"), 55, 88, font: "Sans Bold 16")
end
SpinFrame.every(1000) { clock.redraw }
```

`Paint` has `color`, `clear`, `rect`, `circle`, `line` and `text`.

## Time, sockets and threads

`after(ms)` and `every(ms)` call a block later, and `watch(io)` when there is something to read.
Each gives a `Timer` with `stop`. A block that takes long keeps the window from answering, so do
slow work in a thread and hand over the result with `later`, the only method other threads may
call:

```ruby
Thread.new do
  text = Net::HTTP.get(uri)
  SpinFrame.later { label.text = text }
end
```

An error in any block closes the app and is raised by `SpinFrame.run`.

## Bars, docks and window pictures

These are separate parts, each with its own `require`. They need Wayland.

| Part | What it adds | Needs |
| --- | --- | --- |
| `spin_frame/panels` | `Panel`, a window along the edges of the screen | gtk4-layer-shell, and Hyprland, Sway, KDE or another desktop with layer-shell. Not GNOME |
| `spin_frame/hyprland` | Hyprland's windows, commands and events | Hyprland. No GTK |
| `spin_frame/pictures` | `WindowPicture`, a live picture of another app's window. Experimental: it has no automated test | Spinel, and a desktop with `ext-image-copy-capture`, such as Hyprland |

```ruby
require "spin_frame/panels"

SpinFrame.run("org.example.Bar") do
  Panel.new("bar", Label.new("Hello"), edges: %i[left right top], reserve: true).show
end
```

```ruby
require "spin_frame/hyprland"

hyprland = SpinFrame::Hyprland.new
hyprland.windows.each { |window| puts "#{window.app_id}: #{window.title}" }
loop { hyprland.read_events.each { |event| puts "#{event.name} #{event.data}" } }
```

[`examples/switcher`](examples/switcher/bin/switcher.rb) puts them together: a dock with a live
picture of every window.

## Not yet

Menus, dialogs, lists with many thousands of rows, tabs, drag and drop, and the clipboard. GTK
functions can be called through `SpinFrame::Gtk` with a widget's `handle`, and `on` connects any
signal without arguments. macOS and Windows are not tested.

## Develop

`bin/gui` opens every widget on a hidden screen and compares CRuby with Spinel. `bin/verify`
checks the gem itself, `bin/lint` the style and `bin/strict` the strict files. All but `bin/lint`
need Linux with `libgtk-4-dev`, `libgtk4-layer-shell-dev` and `xvfb`. Pictures have no test, as
they need a real desktop: run `examples/switcher`. `bin/protocols` updates the generated Wayland
code.

## License

MIT
