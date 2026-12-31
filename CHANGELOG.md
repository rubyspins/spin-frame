# Changelog

## 0.1.1

- The gem's files have no `# frozen_string_literal: true`: run Ruby with `--enable-frozen-string-literal` to freeze string literals, as Spinel does.

## 0.1.0

First release.

- Windows, widgets, layout and drawing with GTK 4, on CRuby (through Fiddle) and Spinel.
- Timers, sockets, and `SpinFrame.later` to hand work over from other threads.
- `spin_frame/panels`: bars, docks and overlays on Wayland desktops with layer-shell.
- `spin_frame/hyprland`: Hyprland's windows, commands and events.
- `spin_frame/pictures`, experimental: live pictures of other apps' windows, on Spinel.
