# frozen_string_literal: true

module Loom
  module Models
    # One entry of layout_spec.yml's flows map.
    class FlowDefinition < Lutaml::Model::Serializable
      attribute :name, :string
      attribute :region, :string
      attribute :default_style_id, :string

      key_value do
        map 'name', to: :name
        map 'region', to: :region
        map 'default_style_id', to: :default_style_id
      end
    end
  end
end
