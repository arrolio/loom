# frozen_string_literal: true

module Loom
  module Css
    # One @font-face rule: its declarations and source line.
    FontFace = Data.define(:declarations, :line)
  end
end
