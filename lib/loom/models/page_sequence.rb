# frozen_string_literal: true

module Loom
  module Models
    # One flow_rules.yml page_sequences entry: the running header/footer
    # templates for a page-sequence role. Arrolio substitutes {{name}}
    # with document metadata and %d with the page number.
    class PageSequence < Lutaml::Model::Serializable
      attribute :role, :string
      attribute :header, :string
      attribute :footer, :string
      attribute :header_align, :string
      attribute :footer_align, :string

      key_value do
        map 'role', to: :role
        map 'header', to: :header
        map 'footer', to: :footer
        map 'header_align', to: :header_align
        map 'footer_align', to: :footer_align
      end
    end
  end
end
