# frozen_string_literal: true

module Loom
  module Models
    # The header/footer region extents of a page template ("before" is
    # the top margin box strip, "after" the bottom one), as CSS length
    # strings.
    class RegionExtents < Lutaml::Model::Serializable
      attribute :before, :string
      attribute :after, :string

      key_value do
        map 'before', to: :before
        map 'after', to: :after
      end
    end
  end
end
