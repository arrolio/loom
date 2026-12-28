# frozen_string_literal: true

module Loom
  # One compiler message about a rule or declaration that could not be
  # compiled faithfully. +severity+ is :error when the input could not be
  # compiled at all, or :warning when the declaration was understood but
  # has no Arrolio equivalent (it was dropped).
  class Diagnostic
    SEVERITIES = [:error, :warning].freeze

    attr_reader :severity, :code, :message, :line, :selector

    def initialize(severity:, code:, message:, line: nil, selector: nil)
      unless SEVERITIES.include?(severity)
        raise ArgumentError, "severity must be one of #{SEVERITIES.inspect}, got #{severity.inspect}"
      end

      @severity = severity
      @code = code
      @message = message
      @line = line
      @selector = selector
      freeze
    end

    def error? = @severity == :error
    def warning? = @severity == :warning

    def to_s
      location = [@line && "line #{@line}", @selector && "in #{@selector}"].compact.join(' ')
      prefix = location.empty? ? '' : "#{location}: "
      "#{prefix}#{@severity} #{@code}: #{@message}"
    end

    def ==(other)
      other.is_a?(self.class) &&
        severity == other.severity && code == other.code &&
        message == other.message && line == other.line &&
        selector == other.selector
    end

    alias eql? ==

    def hash = [self.class, severity, code, message, line, selector].hash
  end
end
