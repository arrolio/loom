# frozen_string_literal: true

module Loom
  module Models
    # The layout_spec.yml document Arrolio::LayoutSpec::Loader reads.
    # page_templates, styles and flows are dynamic-key maps (template or
    # style name -> definition), so their values are nested hashes built
    # with lutaml-model's own to_yaml_hash.
    class LayoutSpecDocument < Lutaml::Model::Serializable
      attribute :default_page_template, :string
      attribute :page_templates, :hash
      attribute :odd_page_template, :string
      attribute :even_page_template, :string
      attribute :header_footer, HeaderFooter
      attribute :cover_logo, :hash
      attribute :font_manifest, :hash
      attribute :annotation_lanes, :hash
      attribute :layers, :hash, collection: true
      attribute :styles, :hash
      attribute :flows, :hash
      attribute :first_page_template, :string
      attribute :page_selectors, :hash, collection: true

      key_value do
        map 'default_page_template', to: :default_page_template
        map 'page_templates', to: :page_templates
        map 'odd_page_template', to: :odd_page_template
        map 'even_page_template', to: :even_page_template
        map 'header_footer', to: :header_footer
        map 'cover_logo', to: :cover_logo
        map 'font_manifest', to: :font_manifest
        map 'annotation_lanes', to: :annotation_lanes
        map 'layers', to: :layers
        map 'styles', to: :styles
        map 'flows', to: :flows
        map 'first_page_template', to: :first_page_template
        map 'page_selectors', to: :page_selectors
      end
    end
  end
end
