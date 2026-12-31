# frozen_string_literal: true

require_relative "widget"

module SpinFrame
  # Text to read.
  class Label < Widget
    def initialize(text = "")
      SpinFrame.check
      hold(Gtk.gtk_label_new(SpinFrame.text(text)))
      Gtk.gtk_label_set_wrap(handle, 1)
    end

    def text = Gtk.gtk_label_get_text(handle).to_s

    def text=(text)
      Gtk.gtk_label_set_text(handle, SpinFrame.text(text))
    end

    # Lets the user select and copy the text.
    def selectable
      Gtk.gtk_label_set_selectable(handle, 1)
      self
    end

    # Lines the text up on the left.
    def left
      Gtk.gtk_label_set_xalign(handle, 0.0)
      self
    end
  end

  # A button with a text or another widget on it. The block is called when it is pressed.
  class Button < Widget
    attr_reader :children

    def initialize(content = "", &block)
      SpinFrame.check
      hold(Gtk.gtk_button_new)
      @children = []
      if content.is_a?(Widget)
        @children << content
        Gtk.gtk_button_set_child(handle, content.handle)
      else
        self.text = content
      end
      on_press(&block) if block
    end

    def text=(text)
      @children = []
      Gtk.gtk_button_set_label(handle, SpinFrame.text(text))
    end

    def on_press(&)
      SpinFrame.connect(handle, "clicked") { yield }
      self
    end

    # Presses it, as the user would. Does nothing while it is not enabled.
    def press
      Gtk.g_signal_emit_by_name(handle, "clicked") if enabled?
      nil
    end
  end

  # One line of text to type.
  class Entry < Widget
    def initialize(text = "", hint: "", secret: false)
      SpinFrame.check
      hold(Gtk.gtk_entry_new)
      Gtk.gtk_entry_set_placeholder_text(handle, SpinFrame.text(hint))
      Gtk.gtk_entry_set_visibility(handle, 0) if secret
      self.text = text
    end

    def text = Gtk.gtk_editable_get_text(handle).to_s

    def text=(text)
      Gtk.gtk_editable_set_text(handle, SpinFrame.text(text))
    end

    # Calls the block with the text each time it changes, also when the program changes it.
    def on_change(&)
      # GTK's "changed" comes twice for a new text, the first time without any.
      SpinFrame.connect(handle, "notify::text") { yield(text) }
      self
    end

    # Calls the block with the text when Return is pressed.
    def on_enter(&)
      SpinFrame.connect(handle, "activate") { yield(text) }
      self
    end
  end

  # Many lines of text to type. Put it in a Scroll when the text can be long.
  class TextArea < Widget
    def initialize(text = "")
      SpinFrame.check
      hold(Gtk.gtk_text_view_new)
      Gtk.gtk_text_view_set_wrap_mode(handle, Gtk::WRAP_WORDS)
      @on_change = []
      @replacing = false
      self.text = text
      SpinFrame.connect(buffer, "changed") { changed unless @replacing }
    end

    def text
      from = Gtk.text_start
      to = Gtk.text_end
      Gtk.gtk_text_buffer_get_bounds(buffer, from, to)
      copy = Gtk.gtk_text_buffer_get_text(buffer, from, to, 1)
      text = Gtk.strstr(copy, "").to_s
      Gtk.g_free(copy)
      text
    end

    def text=(text)
      # GTK removes the old text and then adds the new one: that is one change here.
      @replacing = true
      Gtk.gtk_text_buffer_set_text(buffer, SpinFrame.text(text), -1)
      @replacing = false
      changed
    end

    # Calls the block with the text each time it changes, also when the program changes it.
    def on_change(&block)
      @on_change << block
      self
    end

    private

    def changed
      now = text
      @on_change.each { |block| block.call(now) }
      nil
    end

    def buffer = Gtk.gtk_text_view_get_buffer(handle)
  end

  # A box to tick, with a text beside it.
  class Checkbox < Widget
    def initialize(text = "", checked: false, &block)
      SpinFrame.check
      hold(Gtk.gtk_check_button_new_with_label(SpinFrame.text(text)))
      self.checked = checked
      on_change(&block) if block
    end

    def checked? = Gtk.gtk_check_button_get_active(handle) == 1

    def checked=(yes)
      Gtk.gtk_check_button_set_active(handle, yes ? 1 : 0)
    end

    # Calls the block with true or false.
    def on_change(&)
      SpinFrame.connect(handle, "toggled") { yield(checked?) }
      self
    end
  end

  # One of several texts, from a list that opens.
  class Select < Widget
    NONE = 4_294_967_295

    attr_reader :options

    def initialize(options, chosen: 0, &block)
      SpinFrame.check
      @options = options.map { |option| SpinFrame.text(option) }
      list = Gtk.gtk_string_list_new(nil)
      @options.each { |option| Gtk.gtk_string_list_append(list, option) }
      hold(Gtk.gtk_drop_down_new(list, nil)) # which takes the list over
      self.index = chosen
      on_change(&block) if block
    end

    # The number of the chosen text, or nil.
    def index
      number = Gtk.gtk_drop_down_get_selected(handle)
      number == NONE ? nil : number
    end

    def index=(number)
      raise ArgumentError, "there is no option #{number}" unless number.nil? || @options.empty? || (number >= 0 && number < @options.length)

      Gtk.gtk_drop_down_set_selected(handle, number.nil? || @options.empty? ? NONE : number)
    end

    # The chosen text, or nil.
    def value
      number = index
      number.nil? ? nil : @options[number]
    end

    # Calls the block with the chosen text.
    def on_change(&)
      SpinFrame.connect(handle, "notify::selected") { yield(value) }
      self
    end
  end

  # A number between two others, chosen by dragging.
  class Slider < Widget
    def initialize(range = 0..100, value: nil, step: 1, &block)
      SpinFrame.check
      low = range.begin.to_f
      high = range.end.to_f
      raise ArgumentError, "the range has to go up, and step to be above 0" unless low < high && step > 0

      hold(Gtk.gtk_scale_new_with_range(Gtk::HORIZONTAL, low, high, step.to_f))
      Gtk.gtk_scale_set_draw_value(handle, 1)
      self.value = value.nil? ? low : value
      on_change(&block) if block
    end

    def value = Gtk.gtk_range_get_value(handle)

    def value=(number)
      Gtk.gtk_range_set_value(handle, number.to_f)
    end

    # Calls the block with the number, a Float.
    def on_change(&)
      SpinFrame.connect(handle, "value-changed") { yield(value) }
      self
    end
  end

  # How far something is, from 0.0 to 1.0.
  class Progress < Widget
    def initialize(value = 0.0)
      SpinFrame.check
      hold(Gtk.gtk_progress_bar_new)
      self.value = value
    end

    def value=(part)
      Gtk.gtk_progress_bar_set_fraction(handle, part.to_f.clamp(0.0, 1.0))
    end
  end

  # A picture from a file, made smaller to fit.
  class Image < Widget
    def initialize(path)
      SpinFrame.check
      raise ArgumentError, "there is no file #{path}" unless File.file?(path)

      hold(Gtk.gtk_picture_new_for_filename(path))
    end
  end

  # One of the desktop's icons by name, such as "document-save", or an app's.
  class Icon < Widget
    def initialize(name, pixels: 16)
      SpinFrame.check
      hold(Gtk.gtk_image_new_from_icon_name(SpinFrame.text(name)))
      Gtk.gtk_image_set_pixel_size(handle, pixels)
    end
  end

  # Widgets one after another. Row and Column are what programs use.
  class Box < Widget
    attr_reader :children

    def add(*widgets)
      widgets.each do |widget|
        Gtk.gtk_box_append(handle, widget.handle)
        @children << widget
      end
      self
    end

    # Takes a widget out, to put it elsewhere or release it.
    def remove(widget)
      raise ArgumentError, "the widget is not in this box" unless @children.include?(widget)

      Gtk.gtk_box_remove(handle, widget.handle)
      @children.delete(widget)
      widget
    end

    # Takes everything out and releases it.
    def clear
      @children.dup.each { |widget| remove(widget).release }
      self
    end

    private

    def fill(direction, widgets, gap)
      SpinFrame.check
      hold(Gtk.gtk_box_new(direction, gap))
      @children = []
      add(*widgets)
    end
  end

  # Widgets side by side.
  class Row < Box
    def initialize(*widgets, gap: 8) = fill(Gtk::HORIZONTAL, widgets, gap)
  end

  # Widgets below each other.
  class Column < Box
    def initialize(*widgets, gap: 8) = fill(Gtk::VERTICAL, widgets, gap)
  end

  # A widget that may be larger than its room, with bars to move it.
  class Scroll < Widget
    attr_reader :children

    def initialize(widget)
      SpinFrame.check
      hold(Gtk.gtk_scrolled_window_new)
      @children = [widget]
      Gtk.gtk_scrolled_window_set_child(handle, widget.handle)
      grow
    end
  end
end
