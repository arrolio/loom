# frozen_string_literal: true

module Loom
  module Frame
    # Typed FOP `fox:`/`pdf:` and Antenna House `axf:*` extension mapping.
    #
    # Mapped attributes become active style properties, preserved attributes
    # become typed model extras and unsupported/unknown attributes emit a
    # typed diagnostic instead of being silently dropped.
    module Extensions
      AXF_NAMESPACE = 'http://www.antennahouse.com/names/XSL/Extensions'
      FOP_NAMESPACE = 'http://xmlgraphics.apache.org/fop/extensions'
      PDF_NAMESPACE = 'http://xmlgraphics.apache.org/fop/extensions/pdf'

      MAPPED_AXF = {
        'axf:text-orientation' => :text_orientation,
        'axf:text-combine-horizontal' => :text_combine_upright,
        'axf:text-autospace' => :text_autospace,
        'axf:kerning-mode' => :font_kerning
      }.freeze

      PRESERVED_AXF = [
        'axf:punctuation-trim',
        'axf:line-break',
        'axf:text-justify-trim',
        'axf:space-start-punctuation',
        'axf:space-end-punctuation',
        'axf:space-between-punctuation-and-digit',
        'axf:space-between-digit-and-punctuation',
        'axf:avoid-widow-words',
        'axf:avoid-widow-words-cjk-punctuation',
        'axf:hanging-punctuation',
        'axf:kansuji-style',
        'axf:kansuji-letter',
        'axf:kansuji-grouping-letter',
        'axf:number-transform',
        'axf:number-type',
        'axf:page-number-prefix',
        'axf:page-labels-format',
        'axf:page-labels-prefix',
        'axf:reverse-page-number',
        'axf:column-number-format',
        'axf:keep-together-within-dimension',
        'axf:footnote-position',
        'axf:leader-expansion',
        'axf:overflow-condense',
        'axf:overflow'
      ].freeze

      PRESERVED_FOP = [
        'fox:alt-text',
        'fox:title',
        'fox:actual-text',
        'fox:destination',
        'fox:placement',
        'fox:shrink-to-fit',
        'pdf:catalog',
        'pdf:embedded-file',
        'pdf:Keywords'
      ].freeze

      UNSUPPORTED_AXF = [
        'axf:ruby',
        'axf:ruby-base',
        'axf:ruby-text',
        'axf:field-name',
        'axf:form',
        'axf:form-field',
        'axf:annotation-type',
        'axf:pdftag',
        'axf:overprint',
        'axf:bleed',
        'axf:crop-offset'
      ].freeze

      module_function

      # Compiles vendor extension attributes into mapped style properties,
      # preserved typed extras and typed Loom diagnostics.
      def compile_attributes(attributes)
        properties = {}
        extras = {}
        diagnostics = []
        attributes.each do |raw_key, raw_value|
          key = raw_key.to_s
          value = raw_value.to_s
          next unless vendor_attribute?(key)

          if (mapped = MAPPED_AXF[key])
            apply_mapped(mapped, value, properties, extras, diagnostics, key)
          elsif PRESERVED_AXF.include?(key) || PRESERVED_FOP.include?(key)
            extras[extra_key(key)] = typed_value(value)
          else
            diagnostics << Diagnostic.new(
              severity: :warning,
              code: 'LOOM-AXF-001',
              message: extension_message(key)
            )
          end
        end
        { properties: properties, extras: extras, diagnostics: diagnostics.freeze }
      end

      def vendor_attribute?(key)
        key.start_with?('axf:', 'fox:', 'pdf:')
      end

      def extra_key(key)
        key.sub(':', '__').tr('-', '_')
      end

      def typed_value(value)
        stripped = value.strip
        return stripped if stripped.include?(',')

        tokens = stripped.split(/\s+/).map(&:downcase).reject(&:empty?)
        tokens.length <= 1 ? stripped : tokens
      end

      def apply_mapped(property, value, properties, extras, diagnostics, key)
        normalized = value.strip.downcase
        case property
        when :text_orientation
          if ['mixed', 'upright', 'sideways'].include?(normalized)
            properties[:text_orientation] = normalized
          else
            diagnostics << invalid_value(key, value)
          end
        when :text_combine_upright
          properties[:text_combine_upright] = normalized == 'none' ? nil : normalized
        when :text_autospace
          apply_boolean_extension(
            normalized, ['normal', 'auto', 'ideograph-alpha', 'ideograph-numeric'],
            ['none', 'no-autospace'],
            ->(flag) { properties[:text_autospace] = flag },
            diagnostics, key, value
          )
        when :font_kerning
          apply_boolean_extension(
            normalized, ['normal', 'auto', 'contextual'], ['none'],
            ->(flag) { properties[:font_kerning] = flag },
            diagnostics, key, value
          )
        end
      rescue StandardError
        extras[extra_key(key)] = value.strip
      end

      def apply_boolean_extension(normalized, true_tokens, false_tokens, setter, diagnostics, key, value)
        tokens = normalized.split
        if tokens.all? { |token| true_tokens.include?(token) } && !tokens.empty?
          setter.call(true)
        elsif tokens.all? { |token| false_tokens.include?(token) } && !tokens.empty?
          setter.call(false)
        else
          diagnostics << invalid_value(key, value)
        end
      end

      def invalid_value(key, value)
        Diagnostic.new(
          severity: :warning,
          code: 'LOOM-AXF-002',
          message: "Invalid value #{value.inspect} for extension #{key}"
        )
      end

      def extension_message(key)
        if UNSUPPORTED_AXF.include?(key)
          "Unsupported AXF extension #{key} (recognized but not mapped to the Arrolio frame model)"
        elsif key.start_with?('axf:')
          "Unknown AXF extension #{key} (not in the compatibility catalog)"
        else
          "Unsupported vendor extension #{key}"
        end
      end
    end
  end
end
