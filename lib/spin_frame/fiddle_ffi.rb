# frozen_string_literal: true

require "fiddle"

module SpinFrame
  # Spinel's ffi_func and its companions for CRuby, over Fiddle, so that one list of C functions
  # serves both. A library is opened and a function looked up when it is first called.
  module FiddleFFI
    TYPES = {
      int: Fiddle::TYPE_INT, uint: -Fiddle::TYPE_INT, long: Fiddle::TYPE_LONG, ulong: -Fiddle::TYPE_LONG,
      size_t: Fiddle::TYPE_SIZE_T, float: Fiddle::TYPE_FLOAT, double: Fiddle::TYPE_DOUBLE, ptr: Fiddle::TYPE_VOIDP, str: Fiddle::TYPE_VOIDP, void: Fiddle::TYPE_VOID
    }.freeze

    # What each library is called where only its running version is installed.
    FILES = {
      "gtk-4" => %w[libgtk-4.so.1 libgtk-4.1.dylib libgtk-4.so],
      "gtk4-layer-shell" => %w[libgtk4-layer-shell.so.0 libgtk4-layer-shell.so]
    }.freeze

    def self.open(name)
      files = FILES.fetch(name)
      files.each do |file|
        return Fiddle.dlopen(file)
      rescue Fiddle::DLError
        next
      end
      raise LoadError, "#{name} is not installed: no #{files.first}"
    end

    # Libraries that GTK depends on come with it, so only the first one named is opened.
    def ffi_lib(name) = @ffi_lib ||= name

    def ffi_callback(name, arguments, result) = (@ffi_callbacks ||= {})[name] = [arguments, result]

    def ffi_buffer(name, size) = define_singleton_method(name) { (@ffi_buffers ||= {})[name] ||= Fiddle::Pointer.malloc(size, Fiddle::RUBY_FREE) }

    def ffi_func(name, arguments, result, blocking: false) # rubocop:disable Lint/UnusedMethodArgument -- Fiddle never holds the lock
      callbacks = @ffi_callbacks || {}
      types = arguments.map { |type| callbacks.key?(type) ? Fiddle::TYPE_VOIDP : TYPES.fetch(type) }
      function = nil
      define_singleton_method(name) do |*values|
        function ||= Fiddle::Function.new(ffi_library[name.to_s], types, TYPES.fetch(result))
        given = values.each_with_index.map { |value, index| value.is_a?(Method) ? ffi_closure(arguments[index], value) : value }
        ffi_result(result, function.call(*given))
      end
    end

    # Opens the library now, for one that has to come before another.
    def ffi_library = @ffi_library ||= FiddleFFI.open(@ffi_lib)

    private

    def ffi_result(type, value)
      case type
      when :str then value.null? ? nil : value.to_s.force_encoding(Encoding::UTF_8)
      when :ptr then value.null? ? nil : value
      else value
      end
    end

    # C keeps the address, so the closure is kept too: one for each method.
    def ffi_closure(type, method)
      (@ffi_closures ||= {})[[type, method.name]] ||= begin
        arguments, result = @ffi_callbacks.fetch(type)
        Fiddle::Closure::BlockCaller.new(TYPES.fetch(result), arguments.map { |argument| TYPES.fetch(argument) }) { |*values| method.call(*values) }
      end
    end
  end
end
