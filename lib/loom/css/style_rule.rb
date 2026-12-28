# frozen_string_literal: true

module Loom
  module Css
    # One selector from a style rule (comma-separated selector lists are
    # expanded by the parser into one StyleRule per selector).
    StyleRule = Data.define(:selector, :declarations, :line)
  end
end
