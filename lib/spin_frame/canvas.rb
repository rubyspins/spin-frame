# frozen_string_literal: true

require_relative "widget"

module SpinFrame
  # What a Canvas gives its block to draw with. It is good until the block ends. Sizes are in
  # pixels from the top left corner.
  class Paint
    attr_reader :width, :height

    def initialize(cairo, width, height)
      @cairo = cairo
      @width = width
      @height = height
      color("#000000")
    end

    # "#rgb" or "#rrggbb", and how solid it is, for all that is drawn next.
    def color(hex, solid: 1.0)
      digits = hex.delete_prefix("#")
      digits = digits.each_char.map { |digit| digit * 2 }.join if digits.length == 3
      raise ArgumentError, "#{hex.inspect} is no color: use #rrggbb" unless digits.match?(/\A\h{6}\z/)

      Gtk.cairo_set_source_rgba(cairo, part(digits, 0), part(digits, 2), part(digits, 4), solid.to_f)
      self
    end

    # Fills all of the canvas.
    def clear
      Gtk.cairo_paint(cairo)
      self
    end

    # line: draws only the edge, that thick.
    def rect(left, top, width, height, line: nil)
      Gtk.cairo_new_path(cairo)
      Gtk.cairo_rectangle(cairo, left.to_f, top.to_f, width.to_f, height.to_f)
      finish(line)
    end

    def circle(across, down, radius, line: nil)
      Gtk.cairo_new_path(cairo)
      Gtk.cairo_arc(cairo, across.to_f, down.to_f, radius.to_f, 0.0, Math::PI * 2)
      finish(line)
    end

    # Through any number of points, each an Array of two numbers.
    def line(*points, width: 1)
      Gtk.cairo_new_path(cairo)
      points.each_with_index do |point, index|
        across = point[0].to_f
        down = point[1].to_f
        index == 0 ? Gtk.cairo_move_to(cairo, across, down) : Gtk.cairo_line_to(cairo, across, down)
      end
      finish(width)
    end

    # font is a family, style and size, such as "Sans Bold 24".
    def text(string, left, top, font: "Sans 12")
      layout = Gtk.pango_cairo_create_layout(cairo)
      description = Gtk.pango_font_description_from_string(font)
      Gtk.pango_layout_set_font_description(layout, description)
      Gtk.pango_layout_set_text(layout, SpinFrame.text(string), -1)
      Gtk.cairo_move_to(cairo, left.to_f, top.to_f)
      Gtk.pango_cairo_show_layout(cairo, layout)
      Gtk.pango_font_description_free(description)
      Gtk.g_object_unref(layout)
      self
    end

    # The Canvas calls it when the block is done.
    def close = @cairo = nil

    private

    def cairo = @cairo || raise(GoneError, "draw only inside the Canvas's block: call redraw to have it called")
    def part(digits, from) = digits[from, 2].to_s.to_i(16) / 255.0

    def finish(line)
      if line.nil?
        Gtk.cairo_fill(cairo)
      else
        Gtk.cairo_set_line_width(cairo, line.to_f)
        Gtk.cairo_stroke(cairo)
      end
      self
    end
  end

  # An area to draw on. The block draws all of it, each time it is shown, resized or redrawn.
  class Canvas < Widget
    def initialize(width, height, &block)
      SpinFrame.check
      hold(Gtk.gtk_drawing_area_new)
      Gtk.gtk_drawing_area_set_content_width(handle, width)
      Gtk.gtk_drawing_area_set_content_height(handle, height)
      on_draw(&block) if block
    end

    # Calls the block with a Paint, in place of the block before.
    def on_draw(&block)
      Gtk.gtk_drawing_area_set_draw_func(handle, SpinFrame.method(:draw), SpinFrame.keep(block), SpinFrame.method(:drop))
      redraw
      self
    end

    # Has the block called again soon.
    def redraw
      Gtk.gtk_widget_queue_draw(handle)
      nil
    end

    # Calls the block with where the mouse was pressed: across and down.
    def on_press(&block)
      presses = Gtk.gtk_gesture_click_new
      number = SpinFrame.keep(block)
      PressSignal.g_signal_connect_data(presses, "pressed", SpinFrame.method(:pressed), number, SpinFrame.method(:forget), Gtk::SWAPPED)
      Gtk.gtk_widget_add_controller(handle, presses)
      self
    end

    # Calls the block with where the mouse is, as it moves over the canvas.
    def on_move(&block)
      moves = Gtk.gtk_event_controller_motion_new
      number = SpinFrame.keep(block)
      MoveSignal.g_signal_connect_data(moves, "motion", SpinFrame.method(:moved), number, SpinFrame.method(:forget), Gtk::SWAPPED)
      Gtk.gtk_widget_add_controller(handle, moves)
      self
    end
  end

  # Called from GTK.
  class << self
    def draw(_area, cairo, width, height, number)
      paint = Paint.new(cairo, width, height)
      answer { take(number)&.call(paint) }
      paint.close
      nil
    end

    def pressed(number, _times, across, down) = answer { take(number)&.call(across, down) }
    def moved(number, across, down) = answer { take(number)&.call(across, down) }
  end
end
