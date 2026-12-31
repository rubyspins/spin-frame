# frozen_string_literal: true

require_relative "loop"

module SpinFrame
  # What everything inside a window has in common. A widget lives until it is released or its
  # window closes; after that, using it raises GoneError.
  class Widget
    # The GTK object, for functions of SpinFrame::Gtk.
    def handle
      SpinFrame.check
      raise GoneError, "this #{self.class.name} is gone: it was released, or its window was closed" if @handle.nil?

      @handle
    end

    def gone? = @handle.nil?

    def visible? = Gtk.gtk_widget_get_visible(handle) == 1
    def enabled? = Gtk.gtk_widget_get_sensitive(handle) == 1

    def visible=(yes)
      Gtk.gtk_widget_set_visible(handle, yes ? 1 : 0)
    end

    def enabled=(yes)
      Gtk.gtk_widget_set_sensitive(handle, yes ? 1 : 0)
    end

    def tooltip=(text)
      Gtk.gtk_widget_set_tooltip_text(handle, SpinFrame.text(text))
    end

    # These give the widget back, to be chained where it is made.

    # Takes the room that is left over, in one direction or both.
    def grow(across: true, down: true)
      Gtk.gtk_widget_set_hexpand(handle, across ? 1 : 0)
      Gtk.gtk_widget_set_vexpand(handle, down ? 1 : 0)
      self
    end

    # Where it sits in its room: :fill, :start, :center or :end.
    def align(across: :fill, down: :fill)
      Gtk.gtk_widget_set_halign(handle, Gtk::ALIGN.fetch(across))
      Gtk.gtk_widget_set_valign(handle, Gtk::ALIGN.fetch(down))
      self
    end

    # The least it takes, in pixels.
    def size(width, height)
      Gtk.gtk_widget_set_size_request(handle, width, height)
      self
    end

    def margin(pixels)
      Gtk.gtk_widget_set_margin_start(handle, pixels)
      Gtk.gtk_widget_set_margin_end(handle, pixels)
      Gtk.gtk_widget_set_margin_top(handle, pixels)
      Gtk.gtk_widget_set_margin_bottom(handle, pixels)
      self
    end

    # Adds a class for SpinFrame.style. GTK's own include "title-1", "suggested-action" and
    # "destructive-action".
    def style(name)
      Gtk.gtk_widget_add_css_class(handle, name)
      self
    end

    def unstyle(name)
      Gtk.gtk_widget_remove_css_class(handle, name)
      self
    end

    def focus
      Gtk.gtk_widget_grab_focus(handle)
      self
    end

    # Calls the block for a GTK signal the gem has no method for, such as "map".
    def on(signal, &)
      SpinFrame.connect(handle, signal, &)
      self
    end

    # Lets go of the widget and everything in it. Take it out of its box first.
    def release
      return if @handle.nil?

      children.each(&:release)
      held = @handle
      @handle = nil
      Gtk.g_object_unref(held)
      nil
    end

    def children = []

    private

    # Keeps the GTK object alive for as long as this one is used.
    def hold(object) = @handle = Gtk.g_object_ref_sink(object)
  end
end
