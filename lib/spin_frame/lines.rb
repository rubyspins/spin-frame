# frozen_string_literal: true
# strict: true

module SpinFrame
  # Whole lines out of a stream that arrives in pieces, which may end inside a letter.
  class Lines
    def initialize = @rest = "".b

    # Takes the next piece and gives the lines it completes, as UTF-8.
    def add(text)
      parts = (@rest + text.b).split("\n".b, -1)
      @rest = parts.pop || "".b
      parts.map { |line| line.force_encoding(Encoding::UTF_8).scrub }
    end
  end
end
