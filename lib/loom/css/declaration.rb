# frozen_string_literal: true

module Loom
  module Css
    # One +property: value+ pair. +property+ is downcased; +value+ keeps
    # its source text so the compiler can decide how to interpret it.
    Declaration = Data.define(:property, :value, :line)
  end
end
