# frozen_string_literal: true

require_relative "widget"

module SpinFrame
  # A window. The program ends when the last one closes.
  class Window < Widget
    attr_reader :children

    def initialize(title, content = nil, width: 0, height: 0, resizable: true)
      SpinFrame.check
      start(content)
      self.title = title
      Gtk.gtk_window_set_default_size(handle, width > 0 ? width : -1, height > 0 ? height : -1)
      Gtk.gtk_window_set_resizable(handle, 0) unless resizable
    end

    def title=(text)
      Gtk.gtk_window_set_title(handle, SpinFrame.text(text))
    end

    # Puts a widget in the window. What was there before is released.
    def content=(widget)
      before = @children
      Gtk.gtk_window_set_child(handle, widget&.handle)
      @children = widget.nil? ? [] : [widget]
      before.each { |old| old.release unless old.equal?(widget) }
    end

    def show
      Gtk.gtk_window_present(handle)
      self
    end

    def fullscreen=(yes)
      yes ? Gtk.gtk_window_fullscreen(handle) : Gtk.gtk_window_unfullscreen(handle)
    end

    # Closes the window without asking on_close, and releases everything in it.
    def close
      return if gone?

      Gtk.gtk_window_destroy(handle)
      release
    end

    # Calls the block when the user closes the window. The window stays when it answers :stay.
    def on_close(&block)
      @on_close = block
      self
    end

    # Calls the block with a Key. Answer true to keep the key from the widgets.
    def on_key(&block)
      keys = Gtk.gtk_event_controller_key_new
      number = SpinFrame.keep(block)
      KeySignal.g_signal_connect_data(keys, "key-pressed", SpinFrame.method(:key_pressed), number, SpinFrame.method(:forget), Gtk::SWAPPED)
      Gtk.gtk_event_controller_set_propagation_phase(keys, 1) # before the widgets
      Gtk.gtk_widget_add_controller(handle, keys)
      self
    end

    def release
      SpinFrame.closed(self)
      super
    end

    private

    def start(content)
      inside = content&.handle # refused here if it is gone, before there is a window
      hold(Gtk.gtk_application_window_new(SpinFrame.app))
      Gtk.gtk_window_set_child(handle, inside)
      @children = content.nil? ? [] : [content]
      @on_close = nil
      SpinFrame.opened(self)
      SpinFrame.connect(handle, "close-request") do
        close unless @on_close && @on_close.call == :stay
        true
      end
    end
  end

  class << self
    # Called from GTK.
    def key_pressed(number, value, _code, state)
      answer { take(number)&.call(Key.new(name: Gtk.gdk_keyval_name(value).to_s, shift: state & 1 != 0, ctrl: state & 4 != 0, alt: state & 8 != 0)) }
    end
  end
end
