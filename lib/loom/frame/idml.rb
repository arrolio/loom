# frozen_string_literal: true

require 'moxml'

module Loom
  module Frame
    # IDML part-map mapping for frame documents.
    #
    # Arrolio (Rust) owns the ZIP/omnizip package layer; Loom maps the typed
    # frame model to and from the XML parts of an IDML package using moxml.
    # Packaging callers place the returned parts (mimetype first, stored) into
    # an archive.
    module Idml
      MIMETYPE = 'application/vnd.adobe.indesign-idml-package'

      module_function

      # Exports a FrameDocument as a deterministic IDML part map.
      def export(document)
        parts = {
          'mimetype' => MIMETYPE,
          'designmap.xml' => designmap_xml(document),
          'Resources/Graphic.xml' => graphic_xml(document),
          'Resources/Styles.xml' => styles_xml(document)
        }
        document.spreads.each do |spread|
          parts["Spreads/Spread_#{stem(spread.id)}.xml"] = spread_xml(spread)
        end
        document.stories.each do |story|
          parts["Stories/Story_#{stem(story.id)}.xml"] = story_xml(story)
        end
        parts
      end

      # Imports an IDML part map into a FrameDocument.
      def import(parts)
        validate_mimetype!(parts)
        designmap = parse(parts.fetch('designmap.xml'))
        styles = parts['Resources/Styles.xml'] && parse(parts['Resources/Styles.xml'])
        graphic = parts['Resources/Graphic.xml'] && parse(parts['Resources/Graphic.xml'])

        preferences = preferences_from(designmap)
        Models::FrameDocument.new(
          schema: 'arrolio.frame_document',
          schema_version: '0.1.0',
          metadata: metadata_from(designmap),
          preferences: preferences,
          layers: elements(designmap, 'Layer').map { |el| layer_from(el) },
          conditions: elements(designmap, 'Condition').map { |el| condition_from(el) },
          swatches: graphic ? swatches_from(graphic) : [],
          paragraph_styles: styles ? paragraph_styles_from(styles) : [],
          character_styles: styles ? character_styles_from(styles) : [],
          spreads: parts_for(parts, 'Spreads/').map { |key| spread_from(parse(parts.fetch(key))) },
          stories: parts_for(parts, 'Stories/').map { |key| story_from(parse(parts.fetch(key))) }
        )
      end

      def parts_for(parts, prefix)
        keys = parts.keys.select { |key| key.start_with?(prefix) }
        keys.sort!
        keys
      end

      def validate_mimetype!(parts)
        value = parts['mimetype']
        raise ArgumentError, 'IDML part map is missing mimetype' if value.nil?
        return if value == MIMETYPE

        raise ArgumentError, "unexpected IDML mimetype: #{value}"
      end

      def parse(xml)
        Moxml.new(:rexml).parse(xml)
      end

      # ---- import helpers ----

      def local_name(name)
        name.to_s.split(':').last
      end

      def qualified_name(node)
        node.respond_to?(:qualified_name) ? node.qualified_name.to_s : node.name.to_s
      end

      def attr_value(element, name)
        value = element.attribute(name)
        return nil if value.nil?

        value.respond_to?(:value) ? value.value : value.to_s
      end

      def bool_attr(element, name, default: nil)
        raw = attr_value(element, name)
        return default if raw.nil?

        raw.to_s.strip.casecmp('true').zero?
      end

      def float_attr(element, name)
        raw = attr_value(element, name)
        raw && Float(raw.to_s.strip, exception: false)
      end

      def elements(document, name)
        root = document.root
        return [] unless root

        found = root.xpath("//*[local-name()='#{name}']").to_a
        return found unless found.empty?

        local_name(root.name) == name ? [root] : []
      rescue StandardError
        []
      end

      def first_element(document, name)
        list = elements(document, name)
        list.find { |element| attr_value(element, 'Self') } || list.first
      end

      def metadata_from(designmap)
        root = designmap.root
        title = attr_value(root, 'Name')&.delete_suffix('.indd')&.strip
        language = attr_value(root, 'Language')
        Models::FrameMetadata.new(title: title, language: language)
      end

      def preferences_from(designmap)
        pref = first_element(designmap, 'DocumentPreference')
        Models::FramePreferences.new(
          page_width: pref ? float_attr(pref, 'PageWidth') || 595.276 : 595.276,
          page_height: pref ? float_attr(pref, 'PageHeight') || 841.89 : 841.89,
          facing_pages: pref ? bool_attr(pref, 'FacingPages', default: false) : false,
          pages_per_spread: 1
        )
      end

      def layer_from(element)
        Models::FrameLayer.new(
          id: attr_value(element, 'Self'),
          name: attr_value(element, 'Name') || 'Layer',
          visible: bool_attr(element, 'Visible', default: true),
          locked: bool_attr(element, 'Locked', default: false),
          printable: bool_attr(element, 'Printable', default: true),
          conditions: []
        )
      end

      def condition_from(element)
        Models::FrameCondition.new(
          id: attr_value(element, 'Self'),
          name: attr_value(element, 'Name') || 'Condition',
          visible: bool_attr(element, 'Visible', default: true),
          printable: bool_attr(element, 'Printable', default: true)
        )
      end

      def swatches_from(graphic)
        elements(graphic, 'Color').map { |el| color_swatch_from(el) } +
          elements(graphic, 'Swatch').map do |el|
            Models::FrameSwatch.new(
              id: attr_value(el, 'Self'), name: attr_value(el, 'Name'),
              color: { 'space' => 'none' }
            )
          end
      end

      def color_swatch_from(element)
        raw = attr_value(element, 'ColorValue').to_s.delete('[]')
        values = raw.split(/[\s,]+/).filter_map { |part| Float(part, exception: false) }
        space = (attr_value(element, 'Space') || attr_value(element, 'Model')).to_s.downcase
        color = case [space, values.length]
                when ['cmyk', 4]
                  { 'space' => 'cmyk', 'c' => values[0] / 100.0, 'm' => values[1] / 100.0,
                    'y' => values[2] / 100.0, 'k' => values[3] / 100.0 }
                when ['rgb', 3]
                  { 'space' => 'rgb', 'r' => values[0] / 255.0, 'g' => values[1] / 255.0,
                    'b' => values[2] / 255.0 }
                else
                  { 'space' => 'gray', 'value' => (values.first || 0.0) / 100.0 }
                end
        Models::FrameSwatch.new(
          id: attr_value(element, 'Self'), name: attr_value(element, 'Name'), color: color
        )
      end

      def paragraph_styles_from(styles)
        elements(styles, 'ParagraphStyle').map do |el|
          Models::FrameParagraphStyle.new(
            id: attr_value(el, 'Self'), name: attr_value(el, 'Name') || attr_value(el, 'Self'),
            based_on: attr_value(el, 'BasedOn'),
            font_family: applied_font(el),
            font_style: attr_value(el, 'FontStyle'),
            point_size: float_attr(el, 'PointSize'),
            leading: leading_from(el),
            justification: attr_value(el, 'Justification'),
            left_indent: float_attr(el, 'LeftIndent'),
            right_indent: float_attr(el, 'RightIndent'),
            first_line_indent: float_attr(el, 'FirstLineIndent'),
            space_before: float_attr(el, 'SpaceBefore'),
            space_after: float_attr(el, 'SpaceAfter'),
            hyphenate: bool_attr(el, 'Hyphenation'),
            keep_with_next: bool_attr(el, 'KeepWithNext'),
            keep_all_lines_together: bool_attr(el, 'KeepAllLinesTogether'),
            fill_color: attr_value(el, 'FillColor')
          )
        end
      end

      def leading_from(element)
        raw = attr_value(element, 'Leading')
        return nil if raw.nil?
        return 'auto' if raw.to_s.strip.casecmp('auto').zero?

        value = Float(raw.to_s.strip, exception: false)
        value ? { 'fixed' => value } : nil
      end

      def character_styles_from(styles)
        elements(styles, 'CharacterStyle').map do |el|
          Models::FrameCharacterStyle.new(
            id: attr_value(el, 'Self'), name: attr_value(el, 'Name') || attr_value(el, 'Self'),
            based_on: attr_value(el, 'BasedOn'),
            font_family: applied_font(el), font_style: attr_value(el, 'FontStyle'),
            point_size: float_attr(el, 'PointSize'), fill_color: attr_value(el, 'FillColor'),
            underline: bool_attr(el, 'Underline'), strike_thru: bool_attr(el, 'StrikeThru'),
            tracking: float_attr(el, 'Tracking')
          )
        end
      end

      def applied_font(element)
        font = element.xpath(".//*[local-name()='AppliedFont']").first
        text = font&.text&.strip
        text.nil? || text.empty? ? nil : text
      rescue StandardError
        nil
      end

      def spread_from(document)
        spread_el = first_element(document, 'Spread')
        pages = elements(document, 'Page').map do |el|
          Models::FramePage.new(
            id: attr_value(el, 'Self'), name: attr_value(el, 'Name') || '1',
            bounds: bounds_from(attr_value(el, 'GeometricBounds')),
            margins: margins_from(el)
          )
        end
        items = elements(document, 'TextFrame').map { |el| text_frame_from(el) }
        Models::FrameSpread.new(
          id: spread_el ? attr_value(spread_el, 'Self') : "spread-#{pages.length}",
          name: spread_el ? attr_value(spread_el, 'Name') || attr_value(spread_el, 'Self') : 'Spread',
          pages: pages, items: items
        )
      end

      def bounds_from(raw)
        values = raw.to_s.split(/\s+/).map(&:to_f)
        return { 'x' => 0.0, 'y' => 0.0, 'width' => 595.276, 'height' => 841.89 } unless values.length == 4

        top, left, bottom, right = values
        {
          'x' => [left, right].min, 'y' => [top, bottom].min,
          'width' => (right - left).abs, 'height' => (bottom - top).abs
        }
      end

      def margins_from(element)
        pref = element.xpath(".//*[local-name()='MarginPreference']").first
        Models::FramePageMargins.new(
          top: pref ? float_attr(pref, 'Top') || 0.0 : 0.0,
          bottom: pref ? float_attr(pref, 'Bottom') || 0.0 : 0.0,
          left: pref ? float_attr(pref, 'Left') || 0.0 : 0.0,
          right: pref ? float_attr(pref, 'Right') || 0.0 : 0.0,
          columns: pref ? (float_attr(pref, 'ColumnCount') || 1.0).to_i : 1,
          column_gutter: pref ? float_attr(pref, 'ColumnGutter') || 12.0 : 12.0
        )
      end

      def text_frame_from(element)
        Models::FramePageItem.new(
          kind: 'text_frame', id: attr_value(element, 'Self'),
          story_id: attr_value(element, 'ParentStory'),
          bounds: bounds_from(attr_value(element, 'GeometricBounds')),
          previous_frame: usable_ref(attr_value(element, 'PreviousTextFrame')),
          next_frame: usable_ref(attr_value(element, 'NextTextFrame'))
        )
      end

      def usable_ref(value)
        value && !value.empty? && value != 'n' ? value : nil
      end

      def story_from(document)
        story_el = first_element(document, 'Story')
        paragraphs = elements(document, 'ParagraphStyleRange').map do |para|
          paragraph_from(para)
        end
        Models::FrameStory.new(
          id: story_el ? attr_value(story_el, 'Self') : "story-#{paragraphs.length}",
          paragraphs: paragraphs
        )
      end

      def paragraph_from(element)
        style_id = attr_value(element, 'AppliedParagraphStyle')
        runs = element.xpath("./*[local-name()='CharacterStyleRange']").flat_map do |range|
          runs_from(range)
        end
        Models::FrameParagraph.new(style_id: style_id, runs: runs)
      end

      def runs_from(range)
        style_id = attr_value(range, 'AppliedCharacterStyle')
        range.element_children.flat_map do |child|
          case local_name(child.name)
          when 'Content' then [{ 'type' => 'text', 'text' => child.text.to_s, 'style_id' => style_id }.compact]
          when 'Br' then [{ 'type' => 'break' }]
          when 'Tab' then [{ 'type' => 'tab' }]
          else []
          end
        end
      end

      # ---- export helpers ----

      def designmap_xml(document)
        language = document.metadata.language
        language_attr = language ? " Language=\"#{escape(language)}\"" : ''
        root = [
          '<Document xmlns:idPkg="http://ns.adobe.com/AdobeInDesign/idml/1.0/packaging"',
          "DOMVersion=\"15.1\" Name=\"#{escape("#{document.metadata.title}.indd")}\"#{language_attr}>"
        ].join(' ')
        lines = ['<?xml version="1.0" encoding="UTF-8"?>', root]
        document.layers.each do |layer|
          lines << [
            "  <Layer Self=\"#{escape(layer.id)}\" Name=\"#{escape(layer.name)}\"",
            "Visible=\"#{bool(layer.visible)}\" Locked=\"#{bool(layer.locked)}\"",
            "Printable=\"#{bool(layer.printable)}\" />"
          ].join(' ')
        end
        document.spreads.each do |spread|
          lines << "  <idPkg:Spread src=\"Spreads/Spread_#{stem(spread.id)}.xml\" />"
        end
        document.stories.each do |story|
          lines << "  <idPkg:Story src=\"Stories/Story_#{stem(story.id)}.xml\" />"
        end
        lines << '</Document>'
        "#{lines.join("\n")}\n"
      end

      def graphic_xml(document)
        lines = ['<?xml version="1.0" encoding="UTF-8"?>',
                 '<idPkg:Graphic xmlns:idPkg="http://ns.adobe.com/AdobeInDesign/idml/1.0/packaging" DOMVersion="15.1">']
        document.swatches.each do |swatch|
          lines << swatch_xml(swatch)
        end
        lines << '</idPkg:Graphic>'
        "#{lines.join("\n")}\n"
      end

      def swatch_xml(swatch)
        color = swatch.color || {}
        space = color['space'] || color[:space]
        values = case space
                 when 'cmyk' then [color['c'] || color[:c], color['m'] || color[:m],
                                   color['y'] || color[:y], color['k'] || color[:k]].map { |v| (v || 0) * 100 }
                 when 'rgb' then [color['r'] || color[:r], color['g'] || color[:g],
                                  color['b'] || color[:b]].map { |v| (v || 0) * 255 }
                 end
        if values
          [
            "  <Color Self=\"#{escape(swatch.id)}\" Name=\"#{escape(swatch.name)}\"",
            "Model=\"Process\" Space=\"#{space.upcase}\"",
            "ColorValue=\"[#{values.map { |v| format_number(v) }.join(' ')}]\" />"
          ].join(' ')
        else
          "  <Swatch Self=\"#{escape(swatch.id)}\" Name=\"#{escape(swatch.name)}\" />"
        end
      end

      def styles_xml(document)
        lines = ['<?xml version="1.0" encoding="UTF-8"?>',
                 '<idPkg:Styles xmlns:idPkg="http://ns.adobe.com/AdobeInDesign/idml/1.0/packaging" DOMVersion="15.1">',
                 '  <RootParagraphStyleGroup Self="ParagraphStyleGroup">']
        document.paragraph_styles.each do |style|
          attrs = ["Self=\"#{escape(style.id)}\"", "Name=\"#{escape(style.name)}\""]
          attrs << "BasedOn=\"#{escape(style.based_on)}\"" if style.based_on
          attrs << "PointSize=\"#{format_number(style.point_size)}\"" if style.point_size
          attrs << "Leading=\"#{leading_value(style.leading)}\"" if style.leading
          attrs << "Justification=\"#{escape(style.justification)}\"" if style.justification
          attrs << "FillColor=\"#{escape(style.fill_color)}\"" if style.fill_color
          lines << "    <ParagraphStyle #{attrs.join(' ')}>"
          if style.font_family
            lines << [
              '      <Properties><AppliedFont type="string">',
              "#{escape(style.font_family)}</AppliedFont></Properties>"
            ].join
          end
          lines << '    </ParagraphStyle>'
        end
        lines << '  </RootParagraphStyleGroup>'
        lines << '  <RootCharacterStyleGroup Self="CharacterStyleGroup">'
        document.character_styles.each do |style|
          attrs = ["Self=\"#{escape(style.id)}\"", "Name=\"#{escape(style.name)}\""]
          attrs << "BasedOn=\"#{escape(style.based_on)}\"" if style.based_on
          attrs << "PointSize=\"#{format_number(style.point_size)}\"" if style.point_size
          attrs << "FillColor=\"#{escape(style.fill_color)}\"" if style.fill_color
          attrs << "Underline=\"#{bool(style.underline)}\"" unless style.underline.nil?
          lines << "    <CharacterStyle #{attrs.join(' ')} />"
        end
        lines << '  </RootCharacterStyleGroup>'
        lines << '</idPkg:Styles>'
        "#{lines.join("\n")}\n"
      end

      def leading_value(leading)
        if leading.is_a?(Hash)
          value = leading['fixed'] || leading[:fixed]
          value ? format_number(value) : 'Auto'
        elsif leading.is_a?(Numeric)
          format_number(leading)
        else
          leading.to_s
        end
      end

      def spread_xml(spread)
        lines = ['<?xml version="1.0" encoding="UTF-8"?>',
                 '<idPkg:Spread xmlns:idPkg="http://ns.adobe.com/AdobeInDesign/idml/1.0/packaging" DOMVersion="15.1">',
                 "  <Spread Self=\"#{escape(spread.id)}\" Name=\"#{escape(spread.name)}\">"]
        spread.pages.each do |page|
          bounds = page.bounds || {}
          lines << [
            "    <Page Self=\"#{escape(page.id)}\" Name=\"#{escape(page.name)}\"",
            "GeometricBounds=\"#{bounds_xml(bounds)}\">"
          ].join(' ')
          margins = page.margins
          if margins
            lines << [
              "      <MarginPreference Top=\"#{format_number(margins.top)}\"",
              "Bottom=\"#{format_number(margins.bottom)}\" Left=\"#{format_number(margins.left)}\"",
              "Right=\"#{format_number(margins.right)}\" ColumnCount=\"#{margins.columns || 1}\"",
              "ColumnGutter=\"#{format_number(margins.column_gutter || 12.0)}\" />"
            ].join(' ')
          end
          lines << '    </Page>'
        end
        spread.items.each do |item|
          next unless item.kind == 'text_frame'

          lines << [
            "    <TextFrame Self=\"#{escape(item.id)}\"",
            "ParentStory=\"#{escape(item.story_id || 'n')}\"",
            "PreviousTextFrame=\"#{escape(item.previous_frame || 'n')}\"",
            "NextTextFrame=\"#{escape(item.next_frame || 'n')}\"",
            "GeometricBounds=\"#{bounds_xml(item.bounds)}\" />"
          ].join(' ')
        end
        lines << '  </Spread>'
        lines << '</idPkg:Spread>'
        "#{lines.join("\n")}\n"
      end

      def story_xml(story)
        lines = ['<?xml version="1.0" encoding="UTF-8"?>',
                 '<idPkg:Story xmlns:idPkg="http://ns.adobe.com/AdobeInDesign/idml/1.0/packaging" DOMVersion="15.1">',
                 "  <Story Self=\"#{escape(story.id)}\">"]
        (story.paragraphs || []).each do |paragraph|
          style = paragraph.style_id ? " AppliedParagraphStyle=\"#{escape(paragraph.style_id)}\"" : ''
          lines << "    <ParagraphStyleRange#{style}>"
          Array(paragraph.runs).each do |run|
            lines << run_xml(run)
          end
          lines << '    </ParagraphStyleRange>'
        end
        lines << '  </Story>'
        lines << '</idPkg:Story>'
        "#{lines.join("\n")}\n"
      end

      def run_xml(run)
        hash = run.is_a?(Hash) ? stringify(run) : {}
        type = hash['type'] || 'text'
        style = hash['style_id'] ? " AppliedCharacterStyle=\"#{escape(hash['style_id'])}\"" : ''
        case type
        when 'break', 'br' then '      <CharacterStyleRange><Br /></CharacterStyleRange>'
        when 'tab' then '      <CharacterStyleRange><Tab /></CharacterStyleRange>'
        else
          "      <CharacterStyleRange#{style}><Content>#{escape(hash['text'].to_s)}</Content></CharacterStyleRange>"
        end
      end

      def stringify(hash)
        hash.each_with_object({}) { |(key, value), out| out[key.to_s] = value }
      end

      def bounds_xml(bounds)
        hash = stringify(bounds || {})
        x = (hash['x'] || 0.0).to_f
        y = (hash['y'] || 0.0).to_f
        width = (hash['width'] || 0.0).to_f
        height = (hash['height'] || 0.0).to_f
        [y, x, y + height, x + width].map { |value| format_number(value) }.join(' ')
      end

      def escape(value)
        value.to_s.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
             .gsub('"', '&quot;')
      end

      def bool(value)
        value ? 'true' : 'false'
      end

      def format_number(value)
        rounded = value.to_f.round(4)
        return rounded.to_i.to_s if (rounded - rounded.round).abs < 1e-9

        rounded.to_s
      end

      def stem(id)
        id.to_s.gsub(/[^A-Za-z0-9_.-]/, '_')
      end
    end
  end
end
