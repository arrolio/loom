# frozen_string_literal: true

module Loom
  module Css
    # A margin-box at-rule (@top-center { ... }) inside an @page block.
    # +name+ is the box name without the leading at sign ("top-center").
    MarginBox = Data.define(:name, :declarations, :line)
  end
end
