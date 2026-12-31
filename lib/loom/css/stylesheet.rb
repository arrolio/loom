# frozen_string_literal: true

module Loom
  module Css
    # A parsed stylesheet: style rules, @page rules, and the syntax /
    # unsupported-at-rule diagnostics the parser collected.
    Stylesheet = Data.define(:rules, :page_rules, :font_faces, :diagnostics)
  end
end
