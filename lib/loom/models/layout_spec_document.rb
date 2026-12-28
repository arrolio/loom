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
      attribute :styles, :hash
      attribute :flows, :hash

      key_value do
        map 'default_page_template', to: :default_page_template
        map 'page_templates', to: :page_templates
        map 'odd_page_template', to: :odd_page_template
        map 'even_page_template', to: :even_page_template
        map 'header_footer', to: :header_footer
        map 'styles', to: :styles
        map 'flows', to: :flows
      end
    end
  end
end
