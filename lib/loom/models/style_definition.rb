# frozen_string_literal: true

module Loom
  module Models
    # One entry of layout_spec.yml's styles map (Arrolio
    # Style::Definition attributes that CSS can express).
    class StyleDefinition < Lutaml::Model::Serializable
      attribute :parent, :string
      attribute :font_name, :string
      attribute :font_size, :float
      attribute :fill_color, :string
      attribute :line_spacing, :float
      attribute :align, :string
      attribute :valign, :string
      attribute :margin_top, :float
      attribute :margin_right, :float
      attribute :margin_bottom, :float
      attribute :margin_left, :float
      attribute :padding_top, :float
      attribute :padding_right, :float
      attribute :padding_bottom, :float
      attribute :padding_left, :float
      attribute :character_spacing, :float
      attribute :word_spacing, :float
      attribute :keep_together, :boolean
      attribute :page_break_before, :boolean
      attribute :page_break_after, :boolean
      attribute :keep_with_next, :boolean
      attribute :widows, :integer
      attribute :orphans, :integer
      attribute :underline, :boolean
      attribute :text_transform, :string
      attribute :hyphenate, :boolean
      attribute :writing_mode, :string
      attribute :text_orientation, :string
      attribute :text_combine_upright, Lutaml::Model::Type::Value
      attribute :font_weight, :string
      attribute :font_style, :string
      attribute :background_color, :string
      attribute :border, :string
      attribute :text_decoration, :string
      attribute :float, :string
      attribute :position, :string
      attribute :ruby_position, :string
      attribute :ruby_align, :string
      attribute :text_emphasis, :string
      attribute :margin_inline_start, :float
      attribute :margin_inline_end, :float
      attribute :margin_block_start, :float
      attribute :margin_block_end, :float
      attribute :padding_inline_start, :float
      attribute :padding_inline_end, :float
      attribute :padding_block_start, :float
      attribute :padding_block_end, :float

      key_value do
        map 'parent', to: :parent
        map 'font_name', to: :font_name
        map 'font_size', to: :font_size
        map 'fill_color', to: :fill_color
        map 'line_spacing', to: :line_spacing
        map 'align', to: :align
        map 'valign', to: :valign
        map 'margin_top', to: :margin_top
        map 'margin_right', to: :margin_right
        map 'margin_bottom', to: :margin_bottom
        map 'margin_left', to: :margin_left
        map 'padding_top', to: :padding_top
        map 'padding_right', to: :padding_right
        map 'padding_bottom', to: :padding_bottom
        map 'padding_left', to: :padding_left
        map 'character_spacing', to: :character_spacing
        map 'word_spacing', to: :word_spacing
        map 'keep_together', to: :keep_together
        map 'page_break_before', to: :page_break_before
        map 'page_break_after', to: :page_break_after
        map 'keep_with_next', to: :keep_with_next
        map 'widows', to: :widows
        map 'orphans', to: :orphans
        map 'underline', to: :underline
        map 'text_transform', to: :text_transform
        map 'hyphenate', to: :hyphenate
        map 'writing_mode', to: :writing_mode
        map 'text_orientation', to: :text_orientation
        map 'text_combine_upright', to: :text_combine_upright
        map 'font_weight', to: :font_weight
        map 'font_style', to: :font_style
        map 'background_color', to: :background_color
        map 'border', to: :border
        map 'text_decoration', to: :text_decoration
        map 'float', to: :float
        map 'position', to: :position
        map 'ruby_position', to: :ruby_position
        map 'ruby_align', to: :ruby_align
        map 'text_emphasis', to: :text_emphasis
        map 'margin_inline_start', to: :margin_inline_start
        map 'margin_inline_end', to: :margin_inline_end
        map 'margin_block_start', to: :margin_block_start
        map 'margin_block_end', to: :margin_block_end
        map 'padding_inline_start', to: :padding_inline_start
        map 'padding_inline_end', to: :padding_inline_end
        map 'padding_block_start', to: :padding_block_start
        map 'padding_block_end', to: :padding_block_end
      end
    end
  end
end
