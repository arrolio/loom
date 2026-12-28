# frozen_string_literal: true

module Loom
  module Models
    # The four page margins, kept as CSS length strings ("26.5mm") —
    # Arrolio::LayoutSpec::Loader parses the units itself.
    class Margins < Lutaml::Model::Serializable
      attribute :top, :string
      attribute :bottom, :string
      attribute :left, :string
      attribute :right, :string

      key_value do
        map 'top', to: :top
        map 'bottom', to: :bottom
        map 'left', to: :left
        map 'right', to: :right
      end
    end
  end
end
