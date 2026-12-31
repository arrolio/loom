# frozen_string_literal: true

module Loom
  module Models
    # One entry of layout_spec.yml's page_templates map. +page_size+ is
    # an Arrolio page-size name ("A4", "LETTER") or an explicit
    # [width, height] point pair — hence the passthrough Value type.
    class PageTemplate < Lutaml::Model::Serializable
      attribute :page_size, Lutaml::Model::Type::Value
      attribute :margins, Margins
      attribute :region_extents, RegionExtents
      attribute :writing_mode, :string
      attribute :columns, :hash
      attribute :character_grid, :hash
      attribute :furniture, :hash

      key_value do
        map 'page_size', to: :page_size
        map 'margins', to: :margins
        map 'region_extents', to: :region_extents
        map 'writing_mode', to: :writing_mode
        map 'columns', to: :columns
        map 'character_grid', to: :character_grid
        map 'furniture', to: :furniture
      end
    end
  end
end
