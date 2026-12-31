# frozen_string_literal: true
# strict: true

module SpinFrame
  class Error < StandardError; end

  # There is no screen to open a window on.
  class NoDisplayError < Error; end

  # The widget was released, or its window was closed.
  class GoneError < Error; end
end
