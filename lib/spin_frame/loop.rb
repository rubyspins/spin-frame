# frozen_string_literal: true

require_relative "errors"
require_relative "gtk"

# The program's loop: it waits for the user, timers and sockets, and calls blocks. All of it,
# and every widget, belongs to the thread that called SpinFrame.run.
module SpinFrame
  # A key that was pressed. name is GDK's: "a", "A", "Return", "Escape", "Left", "plus".
  Key = Data.define(:name, :shift, :ctrl, :alt)

  # A timer that every or after started.
  class Timer
    def initialize(source, number)
      @source = source
      @number = number
    end

    # Ends it. Does nothing when it has ended already.
    def stop
      return unless SpinFrame.block?(@number)

      Gtk.g_source_remove(@source)
      nil
    end
  end

  NORMAL = 0
  AFTER_EVENTS = 200
  READABLE_OR_CLOSED = 1 | 16
  STYLE_PRIORITY = 600
  STOP_SIGNALS = [2, 15].freeze # INT and TERM

  # The blocks that GTK calls back, by the number it is given.
  @blocks = {}
  @last = 0
  @lock = Mutex.new
  @app = nil
  @thread = nil
  @windows = []
  @failure = nil

  class << self
    # Runs the program until its last window closes or SpinFrame.quit. The block opens the
    # windows. id is the app's name in reverse domain form, such as "org.example.Notes".
    # Starting the same app again shows the window that is open. An error in any block ends the
    # loop and is raised here.
    def run(id, &block)
      raise ArgumentError, "run needs a block" unless block
      raise Error, "SpinFrame.run is running already" if @app
      raise ArgumentError, "#{id.inspect} is no app id: use a form such as org.example.Notes" unless app_id?(id)
      raise NoDisplayError, "there is no display: is DISPLAY or WAYLAND_DISPLAY set?" if Gtk.gtk_init_check == 0

      @failure = nil
      @thread = Thread.current
      @app = Gtk.gtk_application_new(id, 0)
      begin
        loop_with(block)
      ensure
        finish
      end
      failure = @failure
      raise failure if failure

      nil
    end

    def quit
      check
      Gtk.g_application_quit(@app)
      nil
    end

    def running? = !@app.nil?

    # Calls the block once, after so many milliseconds.
    def after(milliseconds, &block)
      check
      number = keep(block)
      Timer.new(Gtk.g_timeout_add_full(NORMAL, milliseconds, method(:once), number, method(:drop)), number)
    end

    # Calls the block every so many milliseconds, until its timer is stopped.
    def every(milliseconds, &block)
      check
      number = keep(block)
      Timer.new(Gtk.g_timeout_add_full(NORMAL, milliseconds, method(:again), number, method(:drop)), number)
    end

    # Calls the block soon, on the thread of the windows. This is the one method that other
    # threads may call, to hand over what they have.
    def later(&block)
      raise Error, "SpinFrame.run is not running" unless running?

      Gtk.g_idle_add_full(AFTER_EVENTS, method(:once), keep(block), method(:drop))
      nil
    end

    # Calls the block whenever the socket or pipe has something to read, or was closed.
    def watch(io, &block)
      check
      number = keep(block)
      Timer.new(Gtk.g_unix_fd_add_full(NORMAL, io.fileno, READABLE_OR_CLOSED, method(:readable), number, method(:drop)), number)
    end

    # Styles every window with GTK's CSS.
    def style(css)
      check
      provider = Gtk.gtk_css_provider_new
      Gtk.gtk_css_provider_load_from_data(provider, text(css), -1)
      Gtk.gtk_style_context_add_provider_for_display(Gtk.gdk_display_get_default, provider, STYLE_PRIORITY)
      Gtk.g_object_unref(provider)
      nil
    end

    # What follows is for the gem's own classes, and for what GTK calls.

    # Refuses what GTK would crash on: a widget before run, or from another thread.
    def check
      raise Error, "call this inside SpinFrame.run" unless @app
      raise Error, "windows belong to the thread of SpinFrame.run: use SpinFrame.later" unless Thread.current == @thread
    end

    attr_reader :app

    # Text as GTK takes it: UTF-8, without the NUL that ends a text in C.
    def text(value)
      string = value.to_s.dup.force_encoding(Encoding::UTF_8)
      string = string.scrub unless string.valid_encoding?
      string.delete("\0")
    end

    def keep(block)
      raise ArgumentError, "this needs a block" unless block

      @lock.synchronize do
        @last += 1
        @blocks[@last] = block
        @last
      end
    end

    def block?(number) = @lock.synchronize { @blocks.key?(number) }
    def take(number) = @lock.synchronize { @blocks[number] }

    # Calls the block each time the object sends a signal, such as "clicked". The block's answer
    # is given to signals that ask for one: true for "dealt with".
    def connect(object, signal, &block)
      Gtk.g_signal_connect_data(object, signal, method(:signalled), keep(block), method(:forget), Gtk::SWAPPED)
      nil
    end

    def opened(window) = @windows << window
    def closed(window) = @windows.delete(window)

    def signalled(number) = answer { take(number)&.call }

    def once(number)
      answer { take(number)&.call }
      0
    end

    def again(number)
      answer { take(number)&.call }
      @failure ? 0 : 1
    end

    def readable(_descriptor, _condition, number)
      answer { take(number)&.call }
      @failure ? 0 : 1
    end

    # GTK is done with the block.
    def drop(number)
      @lock.synchronize { @blocks.delete(number) }
      nil
    end

    def forget(number, _closure) = drop(number)

    # Runs a block for GTK. An error must not leave through GTK's own code, so it is kept, the
    # loop ends, and run raises it.
    def answer
      return 0 if @failure

      yield == true ? 1 : 0
    rescue StandardError => e
      @failure = e
      Gtk.g_application_quit(@app)
      0
    end

    private

    def app_id?(id) = id.is_a?(String) && id.match?(/\A[A-Za-z_][\w-]*(\.[A-Za-z_][\w-]*)+\z/) && id.bytesize < 256

    def loop_with(block)
      started = false
      connect(@app, "activate") do
        if started
          @windows.last&.show
        else
          started = true
          block.call
        end
        nil
      end
      stops = STOP_SIGNALS.map { |signal| Gtk.g_unix_signal_add_full(NORMAL, signal, method(:again), keep(-> { quit }), method(:drop)) }
      Gtk.g_application_run(@app, 0, nil)
      stops.each { |source| Gtk.g_source_remove(source) }
    end

    def finish
      @windows.dup.each(&:close)
      app = @app
      @app = nil
      @thread = nil
      Gtk.g_object_unref(app)
      @lock.synchronize { @blocks.clear }
    end
  end
end
