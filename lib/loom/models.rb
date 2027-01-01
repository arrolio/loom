# frozen_string_literal: true

require 'lutaml/model'

module Loom
  # Lutaml models for the two flavor configuration documents Loom emits:
  # layout_spec.yml (LayoutSpecDocument) and the page-sequence part of
  # flow_rules.yml (FlowRulesDocument). Serialization is entirely
  # lutaml-model's: key_value mappings and to_yaml.
  module Models
    autoload :Margins, 'loom/models/margins'
    autoload :RegionExtents, 'loom/models/region_extents'
    autoload :PageTemplate, 'loom/models/page_template'
    autoload :HeaderFooter, 'loom/models/header_footer'
    autoload :StyleDefinition, 'loom/models/style_definition'
    autoload :FlowDefinition, 'loom/models/flow_definition'
    autoload :LayoutSpecDocument, 'loom/models/layout_spec_document'
    autoload :PageSequence, 'loom/models/page_sequence'
    autoload :FlowRulesDocument, 'loom/models/flow_rules_document'
    autoload :FrameDocument, 'loom/models/frame'
  end
end
