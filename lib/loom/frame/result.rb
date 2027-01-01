# frozen_string_literal: true

module Loom
  module Frame
    # Result of compiling a frame document: Arrolio layout spec, flow rules,
    # streaming FlowEvent JSON Lines and typed diagnostics.
    class Result
      attr_reader :layout_spec, :flow_rules, :flow_events, :diagnostics

      def initialize(layout_spec:, flow_rules:, flow_events:, diagnostics:)
        @layout_spec = layout_spec
        @flow_rules = flow_rules
        @flow_events = flow_events.freeze
        @diagnostics = diagnostics.freeze
        freeze
      end

      def layout_spec_yaml = @layout_spec.to_yaml
      def flow_rules_yaml = @flow_rules&.to_yaml
      def flow_events_jsonl = "#{@flow_events.join("\n")}\n"
      def errors = @diagnostics.select(&:error?)
      def warnings = @diagnostics.select(&:warning?)
      def success? = errors.empty?
    end
  end
end
