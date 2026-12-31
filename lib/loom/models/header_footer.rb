# frozen_string_literal: true

module Loom
  module Models
    # The layout_spec.yml header_footer block: margin sizes in millimetres
    # (Arrolio multiplies them by MM_TO_PT), font name and point size,
    # and the header/footer rule width in points.
    class HeaderFooter < Lutaml::Model::Serializable
      attribute :margin_top, :float
      attribute :margin_bottom, :float
      attribute :margin_lr, :float
      attribute :header_offset, :float
      attribute :footer_offset, :float
      attribute :font_name, :string
      attribute :font_size, :float
      attribute :rule_width, :float
      attribute :header_template, :string
      attribute :footer_template, :string
      attribute :page_margin_boxes, :hash
      attribute :footnote_area, :hash

      key_value do
        map 'margin_top', to: :margin_top
        map 'margin_bottom', to: :margin_bottom
        map 'margin_lr', to: :margin_lr
        map 'header_offset', to: :header_offset
        map 'footer_offset', to: :footer_offset
        map 'font_name', to: :font_name
        map 'font_size', to: :font_size
        map 'rule_width', to: :rule_width
        map 'header_template', to: :header_template
        map 'footer_template', to: :footer_template
        map 'page_margin_boxes', to: :page_margin_boxes
        map 'footnote_area', to: :footnote_area
      end
    end
  end
end
