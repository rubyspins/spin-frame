# frozen_string_literal: true

require "json"
require "socket"
require_relative "lines"

module SpinFrame
  # Hyprland's two sockets: one answers requests, the other tells events. It needs no GTK and
  # works without a window.
  class Hyprland
    # Raised when Hyprland refuses a command.
    class Refused < StandardError; end

    # Raised when no Hyprland answers.
    class NotRunning < StandardError; end

    # An open window. id is the one a WindowPicture takes.
    Window = Data.define(:address, :id, :app_id, :title, :workspace_id, :workspace_name)

    # Something that happened, such as "openwindow". data is the text Hyprland
    # sends with it.
    class Event
      attr_reader :name, :data

      def initialize(name, data)
        @name = name
        @data = data
      end

      def self.parse(line)
        name, data = line.split(">>", 2)
        new(name.to_s, data.to_s)
      end
    end

    # The windows in Hyprland's JSON, in the order they opened. Hyprland lists
    # them in stacking order, which changes as they are raised.
    def self.parse_windows(json) = JSON.parse(json).map { |client| parse_window(client) }.sort_by { |window| window.id.to_i(16) }

    def self.parse_window(client)
      workspace = client["workspace"] || {}
      Window.new(address: client["address"].to_s, id: client["stableId"].to_s, app_id: client["class"].to_s,
        title: client["title"].to_s, workspace_id: workspace["id"].to_i, workspace_name: workspace["name"].to_s)
    end

    # The folder is where the sockets are; by default the running session's.
    def initialize(folder = "#{ENV.fetch("XDG_RUNTIME_DIR", "")}/hypr/#{ENV.fetch("HYPRLAND_INSTANCE_SIGNATURE", "")}")
      @folder = folder
      @lines = Lines.new
      @events = nil
    end

    # Sends a request as hyprctl would and gives the answer.
    def ask(request)
      socket = connect(".socket.sock")
      begin
        socket.write(request)
        socket.read.to_s.force_encoding(Encoding::UTF_8).scrub
      ensure
        socket.close
      end
    end

    def windows = Hyprland.parse_windows(ask("j/clients"))

    # The address of the window with the focus, or "" without one.
    def active_address = JSON.parse(ask("j/activewindow"))["address"].to_s

    # Runs one of Hyprland's Lua dispatchers.
    def dispatch(lua)
      answer = ask("dispatch #{lua}").strip
      raise Refused, answer unless answer == "ok"
    end

    def focus(window) = dispatch("hl.dsp.focus({ window = \"address:#{window.address}\" })")

    # The event socket, to wait on with IO.select or SpinFrame.watch.
    def events = @events ||= connect(".socket2.sock")

    # Waits for something to happen and gives all that did. Raises EOFError once
    # Hyprland is gone.
    def read_events = @lines.add(events.readpartial(65_536)).map { |line| Event.parse(line) }

    private

    def connect(name)
      UNIXSocket.new("#{@folder}/#{name}")
    rescue SystemCallError => e
      raise NotRunning, "Hyprland does not answer at #{@folder}: #{e.class}"
    end
  end
end
