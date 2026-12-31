# frozen_string_literal: true

require_relative "../spin_frame"

module SpinFrame
  # The functions of gtk4-layer-shell.
  module LayerShell
    extend FiddleFFI unless RUBY_ENGINE == "spinel"

    ffi_lib "gtk4-layer-shell"
    ffi_func :gtk_layer_is_supported, [], :int
    ffi_func :gtk_layer_init_for_window, [:ptr], :void
    ffi_func :gtk_layer_set_layer, %i[ptr int], :void
    ffi_func :gtk_layer_set_anchor, %i[ptr int int], :void
    ffi_func :gtk_layer_set_margin, %i[ptr int int], :void
    ffi_func :gtk_layer_set_namespace, %i[ptr str], :void
    ffi_func :gtk_layer_set_keyboard_mode, %i[ptr int], :void
    ffi_func :gtk_layer_auto_exclusive_zone_enable, [:ptr], :void

    LAYERS = { background: 0, bottom: 1, top: 2, overlay: 3 }.freeze
    EDGES = { left: 0, right: 1, top: 2, bottom: 3 }.freeze
    WHEN_ASKED = 2

    def self.number(names, name) = names[name] || raise(ArgumentError, "#{name.inspect} is none of #{names.keys.join(", ")}")

    # It has to be loaded before the Wayland library that GTK brings.
    ffi_library unless RUBY_ENGINE == "spinel"
  end

  # A window without a frame along edges of the screen: a bar, a dock or an overlay. It needs a
  # Wayland compositor with layer-shell, such as Hyprland, Sway or KDE's. GNOME has none.
  class Panel < Window
    # edges is one or more of :left, :right, :top and :bottom; two opposite ones stretch the
    # panel between them. layer is :background, :bottom, :top or :overlay. reserve keeps other
    # windows off its room. keyboard lets widgets in it be typed in.
    def initialize(name, content = nil, edges:, layer: :top, margin: 0, reserve: false, keyboard: false)
      SpinFrame.check
      raise Error, "this desktop has no layer-shell, which panels need" if LayerShell.gtk_layer_is_supported == 0

      # All that can be refused is refused before there is a window, which would keep the program running.
      sides = edges.map { |edge| LayerShell.number(LayerShell::EDGES, edge) }
      level = LayerShell.number(LayerShell::LAYERS, layer)
      start(content)
      LayerShell.gtk_layer_init_for_window(handle)
      LayerShell.gtk_layer_set_namespace(handle, SpinFrame.text(name))
      LayerShell.gtk_layer_set_layer(handle, level)
      attach(sides, margin)
      LayerShell.gtk_layer_auto_exclusive_zone_enable(handle) if reserve
      LayerShell.gtk_layer_set_keyboard_mode(handle, LayerShell::WHEN_ASKED) if keyboard
    end

    # Makes the panel as small as what is in it now, which GTK does not do by itself.
    def fit
      Gtk.gtk_window_set_default_size(handle, 1, 1)
      self
    end

    private

    def attach(sides, margin)
      sides.each do |side|
        LayerShell.gtk_layer_set_anchor(handle, side, 1)
        LayerShell.gtk_layer_set_margin(handle, side, margin)
      end
    end
  end
end
