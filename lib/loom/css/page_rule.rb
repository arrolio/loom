# frozen_string_literal: true

module Loom
  module Css
    # One @page rule. +name+ is the named page ("cover" in @page cover)
    # or nil; +pseudo+ is the page selector pseudo-class (:first, :left,
    # :right, ...) or nil. +declarations+ are the page declarations,
    # +margin_boxes+ the nested margin-box at-rules.
    PageRule = Data.define(:name, :pseudo, :declarations, :margin_boxes, :line)
  end
end
