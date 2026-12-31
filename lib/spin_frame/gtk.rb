# frozen_string_literal: true

require_relative "fiddle_ffi" unless RUBY_ENGINE == "spinel"

module SpinFrame
  # The C functions the gem uses, under their own names. They are not checked in any way: call
  # them only for what the gem has no method for.
  module Gtk
    extend FiddleFFI unless RUBY_ENGINE == "spinel"

    ffi_lib "gtk-4"
    ffi_lib "pangocairo-1.0"
    ffi_lib "pango-1.0"
    ffi_lib "cairo"
    ffi_lib "gio-2.0"
    ffi_lib "gobject-2.0"
    ffi_lib "glib-2.0"

    # Signals are connected "swapped": our number comes first, whatever else the signal has.
    ffi_callback :signal, [:long], :int
    ffi_callback :forget, %i[long ptr], :void
    ffi_callback :gone, [:long], :void
    ffi_callback :tick, [:long], :int
    ffi_callback :readable, %i[int int long], :int
    ffi_callback :drawing, %i[ptr ptr int int long], :void

    ffi_func :gtk_init_check, [], :int
    ffi_func :gtk_application_new, %i[str int], :ptr
    ffi_func :g_application_run, %i[ptr int ptr], :int, blocking: true
    ffi_func :g_application_quit, [:ptr], :void
    ffi_func :g_signal_connect_data, %i[ptr str signal long forget int], :ulong
    ffi_func :g_signal_emit_by_name, %i[ptr str], :void
    ffi_func :g_timeout_add_full, %i[int uint tick long gone], :uint
    ffi_func :g_idle_add_full, %i[int tick long gone], :uint
    ffi_func :g_unix_fd_add_full, %i[int int int readable long gone], :uint
    ffi_func :g_unix_signal_add_full, %i[int int tick long gone], :uint
    ffi_func :g_source_remove, [:uint], :int
    ffi_func :g_object_ref_sink, [:ptr], :ptr
    ffi_func :g_object_unref, [:ptr], :void
    ffi_func :g_free, [:ptr], :void
    # Gives the text at an address, which is all that strstr does with an empty text.
    ffi_func :strstr, %i[ptr str], :str

    ffi_func :gtk_application_window_new, [:ptr], :ptr
    ffi_func :gtk_window_set_title, %i[ptr str], :void
    ffi_func :gtk_window_set_child, %i[ptr ptr], :void
    ffi_func :gtk_window_set_default_size, %i[ptr int int], :void
    ffi_func :gtk_window_set_resizable, %i[ptr int], :void
    ffi_func :gtk_window_fullscreen, [:ptr], :void
    ffi_func :gtk_window_unfullscreen, [:ptr], :void
    ffi_func :gtk_window_present, [:ptr], :void
    ffi_func :gtk_window_close, [:ptr], :void
    ffi_func :gtk_window_destroy, [:ptr], :void

    ffi_func :gtk_widget_add_css_class, %i[ptr str], :void
    ffi_func :gtk_widget_remove_css_class, %i[ptr str], :void
    ffi_func :gtk_widget_set_halign, %i[ptr int], :void
    ffi_func :gtk_widget_set_valign, %i[ptr int], :void
    ffi_func :gtk_widget_set_hexpand, %i[ptr int], :void
    ffi_func :gtk_widget_set_vexpand, %i[ptr int], :void
    ffi_func :gtk_widget_set_size_request, %i[ptr int int], :void
    ffi_func :gtk_widget_set_margin_start, %i[ptr int], :void
    ffi_func :gtk_widget_set_margin_end, %i[ptr int], :void
    ffi_func :gtk_widget_set_margin_top, %i[ptr int], :void
    ffi_func :gtk_widget_set_margin_bottom, %i[ptr int], :void
    ffi_func :gtk_widget_set_sensitive, %i[ptr int], :void
    ffi_func :gtk_widget_get_sensitive, [:ptr], :int
    ffi_func :gtk_widget_set_visible, %i[ptr int], :void
    ffi_func :gtk_widget_get_visible, [:ptr], :int
    ffi_func :gtk_widget_set_tooltip_text, %i[ptr str], :void
    ffi_func :gtk_widget_set_focusable, %i[ptr int], :void
    ffi_func :gtk_widget_grab_focus, [:ptr], :int
    ffi_func :gtk_widget_queue_draw, [:ptr], :void
    ffi_func :gtk_widget_add_controller, %i[ptr ptr], :void
    ffi_func :gtk_event_controller_set_propagation_phase, %i[ptr int], :void

    ffi_func :gtk_box_new, %i[int int], :ptr
    ffi_func :gtk_box_append, %i[ptr ptr], :void
    ffi_func :gtk_box_remove, %i[ptr ptr], :void
    ffi_func :gtk_overlay_new, [], :ptr
    ffi_func :gtk_overlay_set_child, %i[ptr ptr], :void
    ffi_func :gtk_overlay_add_overlay, %i[ptr ptr], :void
    ffi_func :gtk_scrolled_window_new, [], :ptr
    ffi_func :gtk_scrolled_window_set_child, %i[ptr ptr], :void

    ffi_func :gtk_label_new, [:str], :ptr
    ffi_func :gtk_label_set_text, %i[ptr str], :void
    ffi_func :gtk_label_get_text, [:ptr], :str
    ffi_func :gtk_label_set_wrap, %i[ptr int], :void
    ffi_func :gtk_label_set_xalign, %i[ptr float], :void
    ffi_func :gtk_label_set_selectable, %i[ptr int], :void
    ffi_func :gtk_button_new, [], :ptr
    ffi_func :gtk_button_set_label, %i[ptr str], :void
    ffi_func :gtk_button_set_child, %i[ptr ptr], :void
    ffi_func :gtk_entry_new, [], :ptr
    ffi_func :gtk_entry_set_placeholder_text, %i[ptr str], :void
    ffi_func :gtk_entry_set_visibility, %i[ptr int], :void
    ffi_func :gtk_editable_get_text, [:ptr], :str
    ffi_func :gtk_editable_set_text, %i[ptr str], :void
    ffi_func :gtk_text_view_new, [], :ptr
    ffi_func :gtk_text_view_get_buffer, [:ptr], :ptr
    ffi_func :gtk_text_view_set_wrap_mode, %i[ptr int], :void
    ffi_func :gtk_text_buffer_set_text, %i[ptr str int], :void
    ffi_func :gtk_text_buffer_get_bounds, %i[ptr ptr ptr], :void
    ffi_func :gtk_text_buffer_get_text, %i[ptr ptr ptr int], :ptr
    ffi_buffer :text_start, 128 # a GtkTextIter is 80 bytes
    ffi_buffer :text_end, 128
    ffi_func :gtk_check_button_new_with_label, [:str], :ptr
    ffi_func :gtk_check_button_set_active, %i[ptr int], :void
    ffi_func :gtk_check_button_get_active, [:ptr], :int
    ffi_func :gtk_string_list_new, [:ptr], :ptr
    ffi_func :gtk_string_list_append, %i[ptr str], :void
    ffi_func :gtk_drop_down_new, %i[ptr ptr], :ptr
    ffi_func :gtk_drop_down_set_selected, %i[ptr uint], :void
    ffi_func :gtk_drop_down_get_selected, [:ptr], :uint
    ffi_func :gtk_scale_new_with_range, %i[int double double double], :ptr
    ffi_func :gtk_scale_set_draw_value, %i[ptr int], :void
    ffi_func :gtk_range_set_value, %i[ptr double], :void
    ffi_func :gtk_range_get_value, [:ptr], :double
    ffi_func :gtk_progress_bar_new, [], :ptr
    ffi_func :gtk_progress_bar_set_fraction, %i[ptr double], :void
    ffi_func :gtk_picture_new, [], :ptr
    ffi_func :gtk_picture_new_for_filename, [:str], :ptr
    ffi_func :gtk_picture_set_paintable, %i[ptr ptr], :void
    ffi_func :gtk_image_new_from_icon_name, [:str], :ptr
    ffi_func :gtk_image_set_pixel_size, %i[ptr int], :void

    ffi_func :gtk_css_provider_new, [], :ptr
    ffi_func :gtk_css_provider_load_from_data, %i[ptr str long], :void
    ffi_func :gtk_style_context_add_provider_for_display, %i[ptr ptr uint], :void
    ffi_func :gdk_display_get_default, [], :ptr
    ffi_func :gdk_keyval_name, [:uint], :str

    ffi_func :gtk_drawing_area_new, [], :ptr
    ffi_func :gtk_drawing_area_set_content_width, %i[ptr int], :void
    ffi_func :gtk_drawing_area_set_content_height, %i[ptr int], :void
    ffi_func :gtk_drawing_area_set_draw_func, %i[ptr drawing long gone], :void
    ffi_func :cairo_set_source_rgba, %i[ptr double double double double], :void
    ffi_func :cairo_set_line_width, %i[ptr double], :void
    ffi_func :cairo_paint, [:ptr], :void
    ffi_func :cairo_new_path, [:ptr], :void
    ffi_func :cairo_rectangle, %i[ptr double double double double], :void
    ffi_func :cairo_arc, %i[ptr double double double double double], :void
    ffi_func :cairo_move_to, %i[ptr double double], :void
    ffi_func :cairo_line_to, %i[ptr double double], :void
    ffi_func :cairo_fill, [:ptr], :void
    ffi_func :cairo_stroke, [:ptr], :void
    ffi_func :pango_cairo_create_layout, [:ptr], :ptr
    ffi_func :pango_cairo_show_layout, %i[ptr ptr], :void
    ffi_func :pango_layout_set_text, %i[ptr str int], :void
    ffi_func :pango_layout_set_font_description, %i[ptr ptr], :void
    ffi_func :pango_font_description_from_string, [:str], :ptr
    ffi_func :pango_font_description_free, [:ptr], :void

    ffi_func :gtk_event_controller_key_new, [], :ptr
    ffi_func :gtk_event_controller_motion_new, [], :ptr
    ffi_func :gtk_gesture_click_new, [], :ptr

    HORIZONTAL = 0
    VERTICAL = 1
    ALIGN = { fill: 0, start: 1, end: 2, center: 3 }.freeze
    SWAPPED = 2
    WRAP_WORDS = 2
  end

  # The same function once more for signals that tell something, which need another callback.
  module KeySignal
    extend FiddleFFI unless RUBY_ENGINE == "spinel"

    ffi_lib "gtk-4"
    ffi_callback :key, %i[long uint uint int], :int
    ffi_callback :forget, %i[long ptr], :void
    ffi_func :g_signal_connect_data, %i[ptr str key long forget int], :ulong
  end

  # For a press of the mouse.
  module PressSignal
    extend FiddleFFI unless RUBY_ENGINE == "spinel"

    ffi_lib "gtk-4"
    ffi_callback :press, %i[long int double double], :int
    ffi_callback :forget, %i[long ptr], :void
    ffi_func :g_signal_connect_data, %i[ptr str press long forget int], :ulong
  end

  # For the mouse moving.
  module MoveSignal
    extend FiddleFFI unless RUBY_ENGINE == "spinel"

    ffi_lib "gtk-4"
    ffi_callback :move, %i[long double double], :int
    ffi_callback :forget, %i[long ptr], :void
    ffi_func :g_signal_connect_data, %i[ptr str move long forget int], :ulong
  end
end
