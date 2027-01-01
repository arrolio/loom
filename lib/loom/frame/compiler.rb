# frozen_string_literal: true

module Loom
  module Frame
    # Compiles a Models::FrameDocument into Arrolio LayoutSpecDocument,
    # FlowRulesDocument and `arrolio.layout_stream` v1 FlowEvents.
    class Compiler
      DEFAULT_TEMPLATE = 'body'
      DEFAULT_STYLE = 'body'

      JUSTIFICATION = {
        'left' => 'left', 'left_justify' => 'left',
        'center' => 'center', 'center_justify' => 'center',
        'right' => 'right', 'right_justify' => 'right',
        'justify' => 'justify', 'full' => 'justify'
      }.freeze

      def self.compile(document)
        new(document).compile
      end

      def initialize(document)
        @document = document
        @diagnostics = []
      end

      def compile
        validate!
        layout_spec = Models::LayoutSpecDocument.new(
          default_page_template: DEFAULT_TEMPLATE,
          page_templates: { DEFAULT_TEMPLATE => page_template },
          styles: compiled_styles,
          flows: {
            'main' => Models::FlowDefinition.new(
              region: 'body', default_style_id: DEFAULT_STYLE
            ).to_yaml_hash
          }
        )
        flow_rules = Models::FlowRulesDocument.new(
          page_sequences: [
            Models::PageSequence.new(
              role: DEFAULT_TEMPLATE, footer: '%d', footer_align: 'center'
            )
          ]
        )
        Result.new(
          layout_spec: layout_spec,
          flow_rules: flow_rules,
          flow_events: Streaming.events(@document),
          diagnostics: @diagnostics.dup
        )
      end

      private

      def validate!
        duplicate_ids(@document.paragraph_styles, 'paragraph style')
        duplicate_ids(@document.character_styles, 'character style')
        duplicate_ids(@document.spreads, 'spread')
        duplicate_ids(@document.stories, 'story')
        duplicate_ids(@document.sections, 'section')
        validate_style_parents
        validate_frame_story_refs
        validate_section_pages
      end

      def duplicate_ids(items, label)
        seen = {}
        (items || []).each do |item|
          error('LOOM-FRAME-001', "Duplicate #{label} id #{item.id.inspect}") if seen.key?(item.id)
          seen[item.id] = true
        end
      end

      def validate_style_parents
        ids = (@document.paragraph_styles || []).to_h { |style| [style.id, style] }
        (@document.paragraph_styles || []).each do |style|
          next unless style.based_on

          unless ids.key?(style.based_on)
            error('LOOM-FRAME-002',
                  "Paragraph style #{style.id.inspect} is based on unknown style #{style.based_on.inspect}")
          end
          seen = {}
          cursor = style
          while cursor
            if seen.key?(cursor.id)
              error('LOOM-FRAME-003',
                    "Paragraph style inheritance cycle at #{cursor.id.inspect}")
              break
            end
            seen[cursor.id] = true
            cursor = cursor.based_on && ids[cursor.based_on]
          end
        end
      end

      def validate_frame_story_refs
        stories = (@document.stories || []).map(&:id)
        frames = (@document.spreads || []).flat_map { |spread| flatten_items(spread.items) }
        frames.each do |frame|
          next unless frame.story_id

          unless stories.include?(frame.story_id)
            error('LOOM-FRAME-004',
                  "Frame #{frame.id.inspect} references unknown story #{frame.story_id.inspect}")
          end
        end
      end

      def flatten_items(items, out = [])
        (items || []).each do |item|
          out << item
          flatten_items(item.children, out) if item.children && !item.children.empty?
        end
        out
      end

      def validate_section_pages
        pages = (@document.spreads || []).flat_map { |spread| (spread.pages || []).map(&:id) }
        (@document.sections || []).each do |section|
          ([section.page_start] + Array(section.page_ids)).compact.each do |page_id|
            next if pages.include?(page_id)

            error('LOOM-FRAME-005',
                  "Section #{section.id.inspect} references unknown page #{page_id.inspect}")
          end
        end
      end

      def error(code, message)
        @diagnostics << Diagnostic.new(severity: :error, code: code, message: message)
      end

      def page_template
        page = first_page
        preferences = @document.preferences
        width = page&.bounds.is_a?(Hash) ? page.bounds['width'] || page.bounds[:width] : nil
        height = page&.bounds.is_a?(Hash) ? page.bounds['height'] || page.bounds[:height] : nil
        width ||= preferences&.page_width || 595.276
        height ||= preferences&.page_height || 841.89
        margins = margin_hash(page&.margins)
        {
          'page_size' => [width.to_f, height.to_f],
          'margins' => {
            'top' => margins['top'],
            'bottom' => margins['bottom'],
            'left' => margins['left'],
            'right' => margins['right']
          }
        }
      end

      def margin_hash(margins)
        ['top', 'bottom', 'left', 'right'].to_h do |side|
          value = margins&.public_send(side)
          [side, (value || 36.0).to_f]
        end
      end

      def first_page
        (@document.spreads || []).each do |spread|
          page = (spread.pages || []).first
          return page if page
        end
        nil
      end

      def compiled_styles
        styles = {}
        (@document.paragraph_styles || []).each do |style|
          resolved = resolve_style(style)
          next unless resolved

          definition = style_definition(resolved)
          styles[style.id] = definition.to_yaml_hash
        end
        styles
      end

      def resolve_style(style)
        by_id = (@document.paragraph_styles || []).to_h { |item| [item.id, item] }
        chain = []
        seen = {}
        cursor = style
        while cursor
          return nil if seen.key?(cursor.id)

          seen[cursor.id] = true
          chain.unshift(cursor)
          cursor = cursor.based_on && by_id[cursor.based_on]
        end
        chain
      end

      def style_definition(chain)
        attrs = {}
        chain.each do |style|
          attrs[:font_name] = style.font_family if style.font_family
          attrs[:font_size] = style.point_size if style.point_size
          attrs[:line_spacing] = line_spacing(style) if line_spacing(style)
          attrs[:align] = JUSTIFICATION[style.justification] if JUSTIFICATION[style.justification]
          attrs[:margin_top] = style.space_before if style.space_before
          attrs[:margin_bottom] = style.space_after if style.space_after
          attrs[:margin_left] = style.left_indent if style.left_indent
          attrs[:margin_right] = style.right_indent if style.right_indent
          attrs[:keep_together] = style.keep_all_lines_together unless style.keep_all_lines_together.nil?
          attrs[:keep_with_next] = style.keep_with_next unless style.keep_with_next.nil?
          attrs[:hyphenate] = style.hyphenate unless style.hyphenate.nil?
          attrs[:fill_color] = style.fill_color if style.fill_color
        end
        Models::StyleDefinition.new(**attrs)
      end

      def line_spacing(style)
        return nil unless style.leading

        if style.leading.is_a?(Numeric)
          style.point_size ? (style.leading / style.point_size) : nil
        elsif style.leading.is_a?(Hash)
          fixed = style.leading['fixed'] || style.leading[:fixed]
          fixed && style.point_size ? (fixed.to_f / style.point_size) : nil
        end
      end
    end
  end
end
