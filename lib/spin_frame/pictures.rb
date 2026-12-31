# frozen_string_literal: true

raise LoadError, "spin_frame/pictures needs Spinel, which compiles its C code" unless RUBY_ENGINE == "spinel"

require_relative "../spin_frame"

module SpinFrame
  # Live pictures of other apps' windows, from native/capture.h.
  module Capture
    ffi_lib "wayland-client"
    # Spinel folds this when it compiles, but not with an interpolation.
    ffi_source "#include \"" + __dir__ + "/../../native/capture.h\"\n" # rubocop:disable Style/StringConcatenation

    ffi_callback :frame, %i[long ptr int int int], :void

    ffi_func :gdk_wayland_display_get_wl_display, [:ptr], :ptr
    ffi_func :g_bytes_new, %i[ptr size_t], :ptr
    ffi_func :g_bytes_unref, [:ptr], :void
    ffi_func :gdk_memory_texture_new, %i[int int int ptr size_t], :ptr

    ffi_func :spin_capture_connect, [:ptr], :int
    ffi_func :spin_capture_start, %i[str int frame long], :ptr
    ffi_func :spin_capture_next, [:ptr], :void
    ffi_func :spin_capture_stop, [:ptr], :void
  end

  # A live picture of another app's window, of a fixed width. It follows the window until it is
  # stopped, and costs nothing while the window stands still. It needs a Wayland compositor with
  # ext-image-copy-capture.
  class WindowPicture < Widget
    # Milliseconds between two pictures: about 15 a second.
    PAUSE = 66
    # Pixels a picture has for each one of its width, enough for a scaled screen.
    SHARPNESS = 2
    # GdkMemoryFormat's name for what native/capture.h hands over.
    B8G8R8X8 = 29

    @available = nil
    @pictures = {}
    @last = 0

    class << self
      # Whether the compositor can capture windows. The first call asks it.
      def available?
        SpinFrame.check
        @available = Capture.spin_capture_connect(Capture.gdk_wayland_display_get_wl_display(Gtk.gdk_display_get_default)) == 1 if @available.nil?
        @available
      end

      # Gives a running picture the number its frames come with.
      def add(picture)
        @last += 1
        @pictures[@last] = picture
        @last
      end

      def remove(number) = @pictures.delete(number)

      # Called from native/capture.h.
      def frame(number, pixels, width, height, stride)
        SpinFrame.answer do
          picture = @pictures[number]
          if picture
            pixels.nil? ? picture.stop : picture.draw(pixels, width, height, stride)
          end
          nil
        end
        nil
      end

      def continue(number)
        picture = @pictures[number]
        picture&.continue
      end
    end

    # A shorter pause is smoother and costs more: one picture of a window that fills a laptop
    # screen takes about 7 ms of processor time.
    def initialize(width, pause: PAUSE)
      SpinFrame.check
      @width = width
      @pause = pause
      @number = 0
      @capture = nil
      # A picture asks for the room its image has. Laid over a box of the size wanted, it takes
      # the size of the box instead.
      hold(Gtk.gtk_overlay_new)
      @room = Gtk.gtk_box_new(Gtk::HORIZONTAL, 0)
      @image = Gtk.gtk_picture_new
      Gtk.gtk_overlay_set_child(handle, @room)
      Gtk.gtk_overlay_add_overlay(handle, @image)
    end

    def running? = @number != 0

    # Follows the window with this id, a Hyprland::Window's id, in place of the one before. Says
    # whether there is such a window.
    def follow(id)
      raise Error, "this desktop cannot capture windows" unless WindowPicture.available?

      stop
      number = WindowPicture.add(self)
      @capture = Capture.spin_capture_start(id, @width * SHARPNESS, WindowPicture.method(:frame), number)
      if @capture.nil?
        WindowPicture.remove(number)
        return false
      end
      @number = number
      true
    end

    # Stops following, and leaves the last picture there.
    def stop
      return unless running?

      WindowPicture.remove(@number)
      @number = 0
      Capture.spin_capture_stop(@capture)
      @capture = nil
    end

    def release
      stop
      super
    end

    def draw(pixels, width, height, stride)
      Gtk.gtk_widget_set_size_request(@room, @width, @width * height / width)
      bytes = Capture.g_bytes_new(pixels, stride * height)
      texture = Capture.gdk_memory_texture_new(width, height, B8G8R8X8, bytes, stride)
      Gtk.gtk_picture_set_paintable(@image, texture)
      Gtk.g_object_unref(texture)
      Capture.g_bytes_unref(bytes)
      number = @number
      SpinFrame.after(@pause) { WindowPicture.continue(number) }
    end

    def continue = Capture.spin_capture_next(@capture)
  end
end
