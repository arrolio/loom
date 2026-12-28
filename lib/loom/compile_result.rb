# frozen_string_literal: true

module Loom
  # Result of compiling one stylesheet: the LayouSpecDocument, the
  # FlowRulesDocument built from margin boxes (nil when the stylesheet
  # declares none), and every Diagnostic raised along the way.
  class CompileResult
    attr_reader :layout_spec, :flow_rules, :diagnostics

    def initialize(layout_spec:, flow_rules:, diagnostics:)
      @layout_spec = layout_spec
      @flow_rules = flow_rules
      @diagnostics = diagnostics.freeze
      freeze
    end

    def layout_spec_yaml = @layout_spec.to_yaml
    def flow_rules_yaml = @flow_rules&.to_yaml

    def errors = @diagnostics.select(&:error?)
    def warnings = @diagnostics.select(&:warning?)
    def success? = errors.empty?
  end
end
