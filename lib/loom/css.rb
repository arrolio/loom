# frozen_string_literal: true

module Loom
  # The CSS Paged Media subset: plain data types and the parser.
  module Css
    autoload :Declaration, 'loom/css/declaration'
    autoload :MarginBox, 'loom/css/margin_box'
    autoload :PageRule, 'loom/css/page_rule'
    autoload :FontFace, 'loom/css/font_face'
    autoload :StyleRule, 'loom/css/style_rule'
    autoload :Stylesheet, 'loom/css/stylesheet'
    autoload :Parser, 'loom/css/parser'
  end
end
