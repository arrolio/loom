# frozen_string_literal: true

module Loom
  module Models
    # The part of flow_rules.yml Loom derives from CSS margin boxes: the
    # page_sequences list. Merge it with a flavor's adapter/content rules.
    class FlowRulesDocument < Lutaml::Model::Serializable
      attribute :page_sequences, PageSequence, collection: true

      key_value do
        map 'page_sequences', to: :page_sequences
      end
    end
  end
end
