# frozen_string_literal: true

module Loom
  # Compiles a parsed CSS Paged Media stylesheet into an Arrolio
  # LayoutSpecDocument (page templates, styles, flows, header/footer
  # config) plus FlowRulesDocument page sequences from the default
  # @page's margin boxes. Every construct outside the supported subset
  # becomes a Loom::Diagnostic instead of silently disappearing.
  # rubocop:disable-next Metrics/ClassLength
  class Compiler
    DEFAULT_TEMPLATE = 'body'
    DEFAULT_FLOW = 'main'
    DEFAULT_STYLE_ID = 'body'
    ITALIC_STYLE_NAMES = ['italic', 'oblique'].freeze

    MM_TO_PT = 2.83464567
    CM_TO_PT = 28.3464567
    IN_TO_PT = 72.0
    PX_TO_PT = 0.75
    ARROLIO_DEFAULT_MARGIN_PT = 72.0

    # arrolio's PageTemplate defines only A4 and LETTER as named sizes;
    # any other CSS page size compiles to an explicit [w, h] point pair.
    NAMED_PAGE_SIZES = {
      'a4' => [595.276, 841.89],
      'letter' => [612.0, 792.0]
    }.freeze
    PAGE_SIZE_NAMES = { 'a4' => 'A4', 'letter' => 'LETTER' }.freeze
    PAGE_SIZE_TOLERANCE = 0.5

    # Element selectors that name an arrolio built-in style; any other
    # type selector becomes a style id of the same name.
    ELEMENT_STYLE_IDS = {
      'body' => 'body', 'p' => 'body',
      'h1' => 'heading_1', 'h2' => 'heading_2', 'h3' => 'heading_3',
      'h4' => 'heading_4', 'h5' => 'heading_5', 'h6' => 'heading_6',
      'strong' => 'strong', 'b' => 'strong',
      'em' => 'em', 'i' => 'em',
      'code' => 'monospace',
      'pre' => 'preformatted',
      'a' => 'link',
      'table' => 'table', 'td' => 'table_cell', 'th' => 'table_header_cell',
      'caption' => 'figure_caption'
    }.freeze

    GENERIC_FONT_FAMILIES = [
      'serif', 'sans-serif', 'monospace', 'cursive', 'fantasy', 'system-ui', 'ui-serif', 'ui-sans-serif', 'ui-monospace'
    ].freeze

    COLOR_NAMES = [
      'black', 'white', 'red', 'green', 'blue', 'yellow', 'cyan', 'magenta',
      'gray', 'grey', 'silver', 'maroon', 'purple', 'olive', 'navy', 'teal'
    ].freeze
    COLOR_PATTERN = /\A(#[0-9a-f]{3}|#[0-9a-f]{6}|rgb\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*\))\z/i

    LENGTH_PATTERN = /\A(-?(?:\d+\.?\d*|\.\d+))(mm|cm|in|pt|px)?\z/i
    LENGTH_FACTORS = {
      nil => 1.0, 'pt' => 1.0, 'px' => PX_TO_PT,
      'in' => IN_TO_PT, 'cm' => CM_TO_PT, 'mm' => MM_TO_PT
    }.freeze

    # The six margin boxes that sit on the header/footer line; corner and
    # side boxes have no Arrolio equivalent.
    SUPPORTED_MARGIN_BOXES = [
      'top-left', 'top-center', 'top-right', 'bottom-left', 'bottom-center', 'bottom-right'
    ].freeze

    HEADER_FOOTER_OFFSET_MM = 4.0
    HEADER_FOOTER_RULE_WIDTH_PT = 0.5
    HEADER_FOOTER_FONT_NAME = 'Helvetica'
    HEADER_FOOTER_FONT_SIZE_PT = 9.0

    def self.compile(source)
      stylesheet = source.is_a?(Css::Stylesheet) ? source : Css::Parser.parse(source)
      new(stylesheet).compile
    end

    def initialize(stylesheet)
      @stylesheet = stylesheet
      @diagnostics = stylesheet.diagnostics.dup
    end

    def compile
      styles = compile_styles
      pages = compile_pages

      layout_spec = Models::LayoutSpecDocument.new(
        default_page_template: DEFAULT_TEMPLATE,
        page_templates: pages[:templates].transform_values(&:to_yaml_hash),
        odd_page_template: pages[:odd_page_template],
        even_page_template: pages[:even_page_template],
        first_page_template: pages[:first_page_template],
        header_footer: pages[:header_footer],
        font_manifest: compile_font_manifest,
        styles: styles.transform_values(&:to_yaml_hash),
        flows: default_flows.transform_values(&:to_yaml_hash),
        page_selectors: pages[:page_selectors]
      )
      flow_rules = build_flow_rules(pages[:sequences])

      CompileResult.new(layout_spec: layout_spec, flow_rules: flow_rules,
                        diagnostics: @diagnostics.freeze)
    end

    private

    def default_flows
      { DEFAULT_FLOW => Models::FlowDefinition.new(region: 'body', default_style_id: DEFAULT_STYLE_ID) }
    end

    def build_flow_rules(sequences)
      return nil if sequences.nil? || sequences.empty?

      Models::FlowRulesDocument.new(page_sequences: sequences)
    end

    # --- styles ---------------------------------------------------------

    def compile_styles
      attrs_by_id = {}
      @stylesheet.rules.each do |rule|
        style_id = resolve_selector(rule.selector, rule.line)
        next unless style_id

        attrs = (attrs_by_id[style_id] ||= {})
        rule.declarations.each do |declaration|
          apply_style_declaration(attrs, declaration, rule.selector)
        end
      end
      attrs_by_id.transform_values { |attrs| Models::StyleDefinition.new(**attrs) }
    end

    def resolve_selector(selector, line)
      if (match = selector.match(/\A[.#](-?[_a-zA-Z][\w-]*)\z/))
        normalize_style_id(match[1])
      elsif (match = selector.match(/\A([a-zA-Z][\w-]*)\z/))
        element_style_id(match[1], line, selector)
      else
        warning(:unsupported_selector,
                "selector #{selector.inspect} is not supported (use one type, .class or #id selector)",
                line: line, selector: selector)
        nil
      end
    end

    def element_style_id(tag, line, selector)
      id = ELEMENT_STYLE_IDS[tag.downcase]
      return id if id

      normalized = normalize_style_id(tag)
      warning(:unknown_element_selector,
              "#{tag} has no built-in arrolio style; emitting style id #{normalized.inspect}",
              line: line, selector: selector)
      normalized
    end

    def normalize_style_id(name)
      name.tr('-', '_')
    end

    # rubocop:disable-next Metrics/CyclomaticComplexity
    def apply_style_declaration(attrs, declaration, selector)
      property = declaration.property
      value = declaration.value
      case property
      when 'font-family' then assign_font_family(attrs, declaration, selector)
      when 'font-size' then assign_length(attrs, :font_size, declaration, selector)
      when 'font-weight' then assign_font_weight(attrs, declaration, selector)
      when 'font-style' then assign_font_style(attrs, declaration, selector)
      when 'line-height' then assign_line_spacing(attrs, declaration, selector)
      when 'text-align' then assign_keyword(attrs, :align, ['left', 'center', 'right', 'justify'], declaration,
                                            selector)
      when 'vertical-align' then assign_keyword(attrs, :valign, ['top', 'middle', 'bottom'], declaration, selector)
      when 'color' then assign_color(attrs, declaration, selector)
      when 'background-color' then assign_color(attrs, declaration, selector, key: :background_color)
      when 'border' then attrs[:border] = declaration.value.strip unless declaration.value.strip.empty?
      when 'margin' then assign_box_shorthand(attrs, :margin, declaration, selector)
      when 'margin-top', 'margin-right', 'margin-bottom', 'margin-left',
           'padding-top', 'padding-right', 'padding-bottom', 'padding-left',
           'margin-inline-start', 'margin-inline-end', 'margin-block-start',
           'margin-block-end', 'padding-inline-start', 'padding-inline-end',
           'padding-block-start', 'padding-block-end'
        assign_length(attrs, property.tr('-', '_').to_sym, declaration, selector)
      when 'padding' then assign_box_shorthand(attrs, :padding, declaration, selector)
      when 'margin-inline', 'margin-block', 'padding-inline', 'padding-block'
        assign_logical_shorthand(attrs, property, declaration, selector)
      when 'letter-spacing' then assign_spacing(attrs, :character_spacing, declaration, selector)
      when 'word-spacing' then assign_spacing(attrs, :word_spacing, declaration, selector)
      when 'break-before', 'page-break-before' then apply_break_before(attrs, declaration, selector)
      when 'break-after', 'page-break-after' then apply_break_after(attrs, declaration, selector)
      when 'break-inside', 'page-break-inside' then apply_break_inside(attrs, declaration, selector)
      when 'orphans', 'widows' then assign_count(attrs, property.to_sym, declaration, selector)
      when 'text-decoration' then assign_text_decoration(attrs, declaration, selector)
      when 'text-transform' then assign_text_transform(attrs, declaration, selector)
      when 'hyphens' then assign_hyphens(attrs, declaration, selector)
      when 'writing-mode' then assign_writing_mode(attrs, declaration, selector)
      when 'text-orientation'
        assign_keyword(attrs, :text_orientation, ['mixed', 'upright', 'sideways'],
                       declaration, selector)
      when 'text-combine-upright'
        assign_text_combine_upright(attrs, declaration, selector)
      when 'ruby-position'
        assign_keyword(attrs, :ruby_position, ['over', 'under', 'inter-character', 'alternate'],
                       declaration, selector)
      when 'ruby-align'
        assign_keyword(attrs, :ruby_align,
                       ['start', 'center', 'space-between', 'space-around'],
                       declaration, selector)
      when 'text-emphasis' then attrs[:text_emphasis] = declaration.value.strip
      when 'float' then assign_float(attrs, declaration, selector)
      when 'position' then assign_position(attrs, declaration, selector)
      when 'display' then assign_display(declaration, selector)
      when '--loom-parent' then assign_parent(attrs, declaration, selector)
      when 'string-set'
        warning(:unsupported_declaration,
                'string-set is not tracked; reference document metadata in margin-box content with string(name)',
                line: declaration.line, selector: selector)
      when 'page'
        warning(:unsupported_declaration,
                "named page assignment (page: #{value}) is not expressible in an Arrolio flow; " \
                "use @page #{value} for the template geometry",
                line: declaration.line, selector: selector)
      else
        warning(:unsupported_declaration, "#{property} is not supported on #{selector}",
                line: declaration.line, selector: selector)
      end
    end

    def assign_font_family(attrs, declaration, selector)
      name = first_font_family(declaration, selector)
      attrs[:font_name] = name if name
    end

    def assign_length(attrs, key, declaration, selector)
      length = length_to_points(declaration.value, declaration, selector)
      attrs[key] = length unless length.nil?
    end

    def assign_spacing(attrs, key, declaration, selector)
      if declaration.value.strip.downcase == 'normal'
        attrs[key] = 0.0
        return
      end
      assign_length(attrs, key, declaration, selector)
    end

    def assign_keyword(attrs, key, allowed, declaration, selector)
      keyword = declaration.value.strip.downcase
      unless allowed.include?(keyword)
        unsupported_value(declaration, selector, "expected one of #{allowed.join(', ')}")
        return
      end
      attrs[key] = keyword
    end

    def assign_color(attrs, declaration, selector, key: :fill_color)
      value = declaration.value.strip
      unless COLOR_PATTERN.match?(value) || COLOR_NAMES.include?(value.downcase)
        unsupported_value(declaration, selector,
                          "color #{value.inspect} is not a hex, rgb() or arrolio palette name")
        return
      end
      attrs[key] = value
    end

    def assign_font_weight(attrs, declaration, selector)
      value = declaration.value.strip.downcase
      allowed = ['normal', 'bold', 'bolder', 'lighter', '100', '200', '300', '400',
                 '500', '600', '700', '800', '900']
      unless allowed.include?(value)
        unsupported_value(declaration, selector, 'expected a CSS font-weight keyword or 100-900')
        return
      end
      attrs[:font_weight] = value
    end

    def assign_font_style(attrs, declaration, selector)
      assign_keyword(attrs, :font_style, ['normal', 'italic', 'oblique'], declaration, selector)
    end

    def assign_writing_mode(attrs, declaration, selector)
      value = declaration.value.strip.downcase
      modes = {
        'horizontal-tb' => 'lr_tb', 'vertical-rl' => 'tb_rl',
        'vertical-lr' => 'tb_lr', 'lr-tb' => 'lr_tb', 'rl-tb' => 'rl_tb',
        'tb-rl' => 'tb_rl', 'tb-lr' => 'tb_lr'
      }
      unless modes.key?(value)
        unsupported_value(declaration, selector, 'expected horizontal-tb, vertical-rl or vertical-lr')
        return
      end
      attrs[:writing_mode] = modes[value]
    end

    def assign_text_combine_upright(attrs, declaration, selector)
      value = declaration.value.strip.downcase
      if value == 'none'
        attrs[:text_combine_upright] = nil
      elsif value == 'all' || value.match?(/\Adigits(?: [1-4])?\z/)
        attrs[:text_combine_upright] = value
      else
        unsupported_value(declaration, selector, 'expected none, all or digits [1-4]')
      end
    end

    def assign_float(attrs, declaration, selector)
      value = declaration.value.strip.downcase
      allowed = ['none', 'left', 'right', 'footnote', 'page-top', 'page-bottom',
                 'page-left', 'page-right']
      unless allowed.include?(value)
        unsupported_value(declaration, selector, "expected one of #{allowed.join(', ')}")
        return
      end
      attrs[:float] = value
    end

    def assign_position(attrs, declaration, selector)
      value = declaration.value.strip
      if value.match?(/\Arunning\(\s*[A-Za-z_][A-Za-z0-9_-]*\s*\)\z/i) ||
         ['static', 'relative', 'absolute', 'fixed'].include?(value.downcase)
        attrs[:position] = value
      else
        unsupported_value(declaration, selector,
                          'expected static, relative, absolute, fixed or running(name)')
      end
    end

    def assign_display(declaration, selector)
      value = declaration.value.strip.downcase
      allowed = ['block', 'inline', 'inline-block', 'list-item', 'table', 'table-row',
                 'table-cell', 'table-row-group', 'table-header-group',
                 'table-footer-group', 'none']
      return if allowed.include?(value)

      unsupported_value(declaration, selector, "display #{value.inspect} is not supported")
    end

    def assign_logical_shorthand(attrs, property, declaration, selector)
      tokens = declaration.value.strip.split(/\s+/)
      unless (1..2).cover?(tokens.size)
        unsupported_value(declaration, selector, 'expected 1-2 lengths')
        return
      end
      lengths = tokens.map { |token| length_to_points(token, declaration, selector) }
      return if lengths.any?(&:nil?)

      axis = property.split('-').last
      start_key = :"#{property.tr('-', '_')}_start"
      end_key = :"#{property.tr('-', '_')}_end"
      attrs[start_key] = lengths[0]
      attrs[end_key] = lengths[1] || lengths[0]
      axis
    end

    def assign_box_shorthand(attrs, prefix, declaration, selector)
      tokens = declaration.value.strip.split(/\s+/)
      unless (1..4).cover?(tokens.size)
        unsupported_value(declaration, selector, "expected 1-4 lengths, got #{declaration.value.inspect}")
        return
      end
      lengths = tokens.map { |token| length_to_points(token, declaration, selector) }
      return if lengths.any?(&:nil?)

      top, right, bottom, left = expand_box(lengths)
      attrs[:"#{prefix}_top"] = top
      attrs[:"#{prefix}_right"] = right
      attrs[:"#{prefix}_bottom"] = bottom
      attrs[:"#{prefix}_left"] = left
    end

    def expand_box(lengths)
      case lengths.size
      when 1 then [lengths[0], lengths[0], lengths[0], lengths[0]]
      when 2 then [lengths[0], lengths[1], lengths[0], lengths[1]]
      when 3 then [lengths[0], lengths[1], lengths[2], lengths[1]]
      else lengths
      end
    end

    def assign_line_spacing(attrs, declaration, selector)
      value = declaration.value.strip
      if value.match?(/\A\d+(?:\.\d+)?\z/)
        attrs[:line_spacing] = value.to_f
      elsif (match = value.match(/\A(\d+(?:\.\d+)?)%\z/))
        attrs[:line_spacing] = match[1].to_f / 100.0
      elsif value.casecmp?('normal')
        warning(:normal_line_height,
                "line-height: normal compiles to Arrolio's default 1.2",
                line: declaration.line, selector: selector)
        attrs[:line_spacing] = 1.2
      else
        unsupported_value(declaration, selector, 'expected a unitless number or a percentage')
      end
    end

    def apply_break_before(attrs, declaration, selector)
      case declaration.value.strip.downcase
      when 'page', 'always' then attrs[:page_break_before] = true
      when 'auto' then attrs[:page_break_before] = false
      else unsupported_value(declaration, selector, 'expected page, always or auto')
      end
    end

    def apply_break_after(attrs, declaration, selector)
      case declaration.value.strip.downcase
      when 'page', 'always' then attrs[:page_break_after] = true
      when 'avoid' then attrs[:keep_with_next] = true
      when 'auto' then attrs[:page_break_after] = false
      else unsupported_value(declaration, selector, 'expected page, always, avoid or auto')
      end
    end

    def apply_break_inside(attrs, declaration, selector)
      case declaration.value.strip.downcase
      when 'avoid' then attrs[:keep_together] = true
      when 'auto' then attrs[:keep_together] = false
      else unsupported_value(declaration, selector, 'expected avoid or auto')
      end
    end

    def assign_count(attrs, key, declaration, selector)
      value = declaration.value.strip
      unless value.match?(/\A[1-9]\d*\z/)
        unsupported_value(declaration, selector, 'expected a positive integer')
        return
      end
      attrs[key] = value.to_i
    end

    def assign_text_decoration(attrs, declaration, selector)
      value = declaration.value.strip.downcase
      case value
      when 'underline' then attrs[:underline] = true
      when 'none'
        attrs[:underline] = false
        attrs[:text_decoration] = nil
      when 'line-through'
        attrs[:text_decoration] = 'line-through'
      when 'overline'
        attrs[:text_decoration] = 'overline'
      else
        unsupported_value(declaration, selector,
                          'expected underline, line-through, overline or none')
      end
    end

    def assign_text_transform(attrs, declaration, selector)
      value = declaration.value.strip.downcase
      if value == 'none'
        attrs[:text_transform] = nil
      elsif ['uppercase', 'lowercase', 'capitalize'].include?(value)
        attrs[:text_transform] = value
      else
        unsupported_value(declaration, selector, 'expected uppercase, lowercase, capitalize or none')
      end
    end

    def assign_hyphens(attrs, declaration, selector)
      case declaration.value.strip.downcase
      when 'auto' then attrs[:hyphenate] = true
      when 'none', 'manual' then attrs[:hyphenate] = false
      else unsupported_value(declaration, selector, 'expected auto, manual or none')
      end
    end

    def assign_parent(attrs, declaration, selector)
      name = strip_quotes(declaration.value.strip)
      unless name.match?(/\A[_a-zA-Z][\w-]*\z/)
        unsupported_value(declaration, selector, 'expected a style id')
        return
      end
      attrs[:parent] = normalize_style_id(name)
    end

    # --- pages ----------------------------------------------------------

    def compile_pages
      sections = collect_page_sections
      default_section = sections.delete([nil, nil])
      default_props = new_page_props
      fold_page_declarations(default_props, default_section ? default_section[:declarations] : [], '@page')
      margin_boxes = compile_margin_boxes(default_section ? default_section[:margin_boxes] : [])
      apply_margin_box_extents(default_props, margin_boxes)

      templates = { DEFAULT_TEMPLATE => build_page_template(default_props) }
      template_props = { DEFAULT_TEMPLATE => default_props }
      odd_template = nil
      even_template = nil
      first_template = nil
      page_selectors = []

      sections.each do |(name, pseudo), section|
        template_name, base_name = page_template_identity(name, pseudo)
        unless template_name
          warning(:unsupported_page_selector,
                  "@page #{[name, pseudo].compact.join(':')} is not supported",
                  line: section[:line])
          next
        end
        if base_name && !templates.key?(base_name)
          templates[base_name] = build_page_template(copy_page_props(default_props))
          template_props[base_name] = copy_page_props(default_props)
        end
        warn_on_ignored_margin_boxes(section, name, pseudo)
        parent_props = if base_name && template_props[base_name]
                         copy_page_props(template_props[base_name])
                       else
                         copy_page_props(default_props)
                       end
        fold_page_declarations(parent_props, section[:declarations],
                               "@page #{[name, pseudo].compact.join(':')}")
        templates[template_name] = build_page_template(parent_props)
        template_props[template_name] = parent_props
        register_page_selector(template_name, name, pseudo, page_selectors)
        case pseudo.to_s
        when 'left'
          even_template = template_name
        when 'right'
          odd_template = template_name
        when 'first'
          first_template = template_name
        end
      end

      header_footer, sequences = build_header_footer(margin_boxes, default_props)

      {
        templates: templates, odd_page_template: odd_template, even_page_template: even_template,
        first_page_template: first_template, header_footer: header_footer,
        sequences: sequences, page_selectors: page_selectors
      }
    end

    def page_template_identity(name, pseudo)
      pseudo_s = pseudo.to_s
      return ["#{name}_#{page_pseudo_key(pseudo_s)}", name] if name && pseudo
      return [name, nil] if name && pseudo.nil?
      return ['left', nil] if pseudo_s == 'left'
      return ['right', nil] if pseudo_s == 'right'
      return ['first', nil] if pseudo_s == 'first'
      return ['blank', nil] if pseudo_s == 'blank'
      return [page_pseudo_key(pseudo_s), nil] if pseudo_s.match?(/\Anth\([^)]+\)\z/i)

      [nil, nil]
    end

    def page_pseudo_key(pseudo)
      pseudo.gsub(/[^a-z0-9]+/i, '_').gsub(/\A_+|_+\z/, '').downcase
    end

    def register_page_selector(template_name, name, pseudo, selectors)
      return if name.nil? && pseudo.nil?

      selector = ['@page', name, pseudo].compact.join(':')
      selector = "@page :#{pseudo}" if name.nil? && pseudo
      selectors << {
        'selector' => selector, 'template' => template_name,
        'name' => name&.to_s, 'pseudo' => pseudo&.to_s
      }.compact
    end

    def collect_page_sections
      sections = {}
      @stylesheet.page_rules.each do |rule|
        key = classify_page_rule(rule)
        next unless key

        section = (sections[key] ||= { declarations: [], margin_boxes: [], line: rule.line })
        section[:declarations].concat(rule.declarations)
        section[:margin_boxes].concat(rule.margin_boxes)
      end
      sections
    end

    def classify_page_rule(rule)
      pseudo = rule.pseudo.to_s
      valid = pseudo.empty? || ['left', 'right', 'first', 'blank'].include?(pseudo) ||
              pseudo.match?(/\Anth\([^)]+\)\z/i)
      unless valid
        warning(:unsupported_page_selector,
                "@page :#{pseudo} is not supported; use :left, :right, :first, :blank or :nth()",
                line: rule.line, selector: "@page :#{pseudo}")
        return nil
      end
      [rule.name, rule.pseudo]
    end

    def warn_on_ignored_margin_boxes(section, name, pseudo)
      return if name.nil? && pseudo.nil?
      return if section[:margin_boxes].empty?

      label = [name, pseudo].compact.join(':')
      warning(:unsupported_margin_box,
              "margin boxes on @page #{label} are not supported; " \
              'only the default @page margin boxes become the Arrolio header/footer',
              line: section[:line], selector: "@page #{label}")
    end

    def new_page_props
      { page_size: nil, margins: {}, region_extents: {}, writing_mode: nil,
        columns: nil }
    end

    def copy_page_props(props)
      { page_size: props[:page_size], margins: props[:margins].dup,
        region_extents: props[:region_extents].dup,
        writing_mode: props[:writing_mode],
        columns: props[:columns]&.transform_values { |value| value.is_a?(Hash) ? value.dup : value } }
    end

    def fold_page_declarations(props, declarations, selector)
      declarations.each { |declaration| apply_page_declaration(props, declaration, selector) }
    end

    def apply_page_declaration(props, declaration, selector)
      case declaration.property
      when 'size'
        size = page_size_value(declaration, selector)
        props[:page_size] = size unless size.nil?
      when 'margin'
        margin_shorthand(declaration, selector).each { |side, length| props[:margins][side] = length }
      when 'margin-top', 'margin-right', 'margin-bottom', 'margin-left'
        length = margin_length(declaration.value, declaration, selector)
        props[:margins][declaration.property.split('-').last.to_sym] = length if length
      when 'writing-mode'
        mode = page_writing_mode(declaration, selector)
        props[:writing_mode] = mode if mode
      when 'column-count', 'columns', 'column-gap', 'column-rule'
        apply_page_column_declaration(props, declaration, selector)
      else
        warning(:unsupported_declaration, "#{declaration.property} is not supported in #{selector}",
                line: declaration.line, selector: selector)
      end
    end

    def page_writing_mode(declaration, selector)
      value = declaration.value.strip.downcase
      modes = {
        'horizontal-tb' => 'lr_tb', 'vertical-rl' => 'tb_rl',
        'vertical-lr' => 'tb_lr', 'lr-tb' => 'lr_tb', 'rl-tb' => 'rl_tb',
        'tb-rl' => 'tb_rl', 'tb-lr' => 'tb_lr'
      }
      return modes[value] if modes.key?(value)

      unsupported_value(declaration, selector, 'expected horizontal-tb, vertical-rl or vertical-lr')
      nil
    end

    def apply_page_column_declaration(props, declaration, selector)
      columns = (props[:columns] ||= { 'count' => 1, 'gap' => 0.0 })
      case declaration.property
      when 'column-count'
        value = declaration.value.strip
        unless value.match?(/\A[1-9]\d*\z/)
          unsupported_value(declaration, selector, 'expected a positive integer')
          return
        end
        columns['count'] = value.to_i
      when 'columns'
        value = declaration.value.strip
        if (match = value.match(/\A([1-9]\d*)\z/))
          columns['count'] = match[1].to_i
        else
          unsupported_value(declaration, selector, 'expected a column count')
        end
      when 'column-gap'
        length = length_to_points(declaration.value, declaration, selector)
        columns['gap'] = length unless length.nil?
      when 'column-rule'
        rule = parse_column_rule(declaration, selector)
        columns['rule'] = rule if rule
      end
    end

    def parse_column_rule(declaration, selector)
      tokens = declaration.value.strip.split(/\s+/)
      rule = { 'width' => 0.5, 'style' => 'solid', 'color' => 'black' }
      tokens.each do |token|
        down = token.downcase
        if ['solid', 'dashed', 'dotted', 'double'].include?(down)
          rule['style'] = down
        elsif COLOR_PATTERN.match?(token) || COLOR_NAMES.include?(down)
          rule['color'] = token
        elsif (length = parse_length(token))
          rule['width'] = length
        else
          unsupported_value(declaration, selector, "column-rule token #{token.inspect} is unsupported")
          return nil
        end
      end
      rule
    end

    def margin_shorthand(declaration, selector)
      tokens = declaration.value.strip.split(/\s+/)
      unless (1..4).cover?(tokens.size)
        unsupported_value(declaration, selector, "expected 1-4 lengths, got #{declaration.value.inspect}")
        return {}
      end
      lengths = tokens.map { |token| margin_length(token, declaration, selector) }
      return {} if lengths.any?(&:nil?)

      top, right, bottom, left = expand_box(lengths)
      { top: top, right: right, bottom: bottom, left: left }
    end

    def margin_length(value, declaration, selector)
      match = LENGTH_PATTERN.match(value.strip)
      unless match
        unsupported_value(declaration, selector, "#{value.strip.inspect} is not a length")
        return nil
      end
      "#{match[1]}#{match[2]&.downcase}"
    end

    def page_size_value(declaration, selector)
      tokens = declaration.value.strip.split(/\s+/)
      orientation = nil
      named = nil
      lengths = []
      tokens.each do |token|
        down = token.downcase
        if ['portrait', 'landscape'].include?(down)
          orientation = down
        elsif NAMED_PAGE_SIZES.key?(down)
          named = down
        elsif LENGTH_PATTERN.match?(token)
          lengths << token
        else
          unsupported_value(declaration, selector, "page size token #{token.inspect} is not supported")
          return nil
        end
      end
      return named_page_size(named, orientation) if named && lengths.empty?
      return explicit_page_size(lengths, orientation) if named.nil? && lengths.size == 2

      unsupported_value(declaration, selector,
                        'expected a named size (A4, Letter), explicit <length> <length>, ' \
                        'or either with portrait/landscape')
      nil
    end

    def named_page_size(name, orientation)
      width, height = NAMED_PAGE_SIZES.fetch(name)
      return PAGE_SIZE_NAMES.fetch(name) if orientation.nil? || orientation == 'portrait'

      [height, width]
    end

    def explicit_page_size(lengths, orientation)
      width = parse_length(lengths[0])
      height = parse_length(lengths[1])
      width, height = height, width if orientation == 'landscape'
      match = NAMED_PAGE_SIZES.find do |_name, (w, h)|
        (width - w).abs <= PAGE_SIZE_TOLERANCE && (height - h).abs <= PAGE_SIZE_TOLERANCE
      end
      match ? PAGE_SIZE_NAMES.fetch(match[0]) : [width.round(2), height.round(2)]
    end

    def build_page_template(props)
      Models::PageTemplate.new(
        page_size: props[:page_size],
        margins: build_margins_model(props[:margins]),
        region_extents: build_region_extents_model(props[:region_extents]),
        writing_mode: props[:writing_mode], columns: props[:columns]
      )
    end

    def build_margins_model(margins)
      return nil if margins.empty?

      Models::Margins.new(
        top: margins[:top], bottom: margins[:bottom], left: margins[:left], right: margins[:right]
      )
    end

    def build_region_extents_model(extents)
      return nil if extents.compact.empty?

      Models::RegionExtents.new(before: extents[:before], after: extents[:after])
    end

    # --- margin boxes ---------------------------------------------------

    def compile_margin_boxes(boxes)
      top = []
      bottom = []
      boxes.each do |box|
        selector = "@#{box.name}"
        unless SUPPORTED_MARGIN_BOXES.include?(box.name)
          warning(:unsupported_margin_box,
                  "#{selector} is not supported; Arrolio supports top/bottom margin boxes",
                  line: box.line, selector: selector)
          next
        end
        compiled = compile_margin_box(box)
        if box.name.start_with?('top-')
          top << compiled
        else
          bottom << compiled
        end
      end
      { top: top, bottom: bottom }
    end

    def compile_margin_box(box)
      selector = "@#{box.name}"
      info = { align: box.name.split('-').last, text: nil, font_name: nil, font_size: nil,
               rule_width: nil, height: nil }
      box.declarations.each do |declaration|
        case declaration.property
        when 'content' then info[:text] = compile_content(declaration, selector)
        when 'font-family'
          font = first_font_family(declaration, selector)
          info[:font_name] = font if font
        when 'font-size'
          size = length_to_points(declaration.value, declaration, selector)
          info[:font_size] = size unless size.nil?
        when 'height'
          height = margin_length(declaration.value, declaration, selector)
          info[:height] = height if height
        when 'border-top', 'border-bottom'
          width = border_width(declaration, selector)
          info[:rule_width] = width unless width.nil?
        else
          warning(:unsupported_declaration, "#{declaration.property} is not supported in #{selector}",
                  line: declaration.line, selector: selector)
        end
      end
      info
    end

    def first_font_family(declaration, selector)
      first = declaration.value.split(',').first.to_s.strip
      name = strip_quotes(first)
      if name.empty? || GENERIC_FONT_FAMILIES.include?(name.downcase)
        unsupported_value(declaration, selector,
                          "generic font family #{first.inspect} has no arrolio font; name a font explicitly")
        return nil
      end
      name
    end

    def border_width(declaration, selector)
      tokens = declaration.value.strip.split(/\s+/)
      return 0.0 if tokens.include?('none') && tokens.none? { |token| LENGTH_PATTERN.match?(token) }

      width_token = tokens.find { |token| LENGTH_PATTERN.match?(token) }
      unless width_token
        unsupported_value(declaration, selector, 'expected a border width (e.g. 0.5pt solid black) or none')
        return nil
      end
      parse_length(width_token)
    end

    # Translates a CSS content list into an Arrolio running-text template:
    # counter(page) -> %d, string(name) -> {{name}}, quoted strings stay.
    def compile_content(declaration, selector)
      text = +''
      content_tokens(declaration.value).each do |kind, token|
        if kind == :string
          text << token
          next
        end

        case token.downcase
        when 'none', 'normal' then return nil
        when /\Acounter\(\s*page\s*\)\z/ then text << '%d'
        when /\Astring\(\s*([\w-]+)\s*\)\z/ then text << "{{#{Regexp.last_match(1)}}}"
        when /\Acounter\(\s*pages\s*\)\z/ then text << '%p'
        when /\Aelement\(\s*([\w-]+)\s*\)\z/ then text << "{{element:#{Regexp.last_match(1)}}}"
        else
          unsupported_value(declaration, selector,
                            "content token #{token.inspect} is not supported " \
                            '(use quoted strings, counter(page), counter(pages), ' \
                            'string(name) or element(name))')
        end
      end
      text
    end

    def content_tokens(value)
      tokens = []
      index = 0
      while index < value.length
        char = value[index]
        if char.match?(/\s/)
          index += 1
        elsif ['"', "'"].include?(char)
          index, text = read_content_string(value, index)
          tokens << [:string, text]
        else
          start = index
          index += 1 while index < value.length && !value[index].match?(/\s/)
          tokens << [:token, value[start...index]]
        end
      end
      tokens
    end

    def read_content_string(value, index)
      quote = value[index]
      index += 1
      text = +''
      while index < value.length && value[index] != quote
        index += 1 if value[index] == '\\' && index + 1 < value.length
        text << value[index]
        index += 1
      end
      [index + 1, text]
    end

    def apply_margin_box_extents(props, margin_boxes)
      before = Array(margin_boxes[:top]).filter_map { |box| box[:height] }.first
      after = Array(margin_boxes[:bottom]).filter_map { |box| box[:height] }.first
      props[:region_extents][:before] = before if before
      props[:region_extents][:after] = after if after
    end

    def build_header_footer(margin_boxes, default_props)
      top_boxes = Array(margin_boxes[:top])
      bottom_boxes = Array(margin_boxes[:bottom])
      top = top_boxes.first
      bottom = bottom_boxes.first
      return [nil, nil] unless top || bottom
      return [nil, nil] if [top&.dig(:text), bottom&.dig(:text)].compact.all?(&:empty?)

      warn_on_conflicting_box_styles(top, bottom)
      multi_box = top_boxes.length > 1 || bottom_boxes.length > 1
      header_template = multi_box ? compose_margin_box_text(top_boxes) : nil
      footer_template = multi_box ? compose_margin_box_text(bottom_boxes) : nil
      boxes = {}
      if multi_box
        { 'left' => 'left', 'center' => 'center', 'right' => 'right' }.each do |align, key|
          top_box = top_boxes.find { |box| box[:align] == align }
          bottom_box = bottom_boxes.find { |box| box[:align] == align }
          boxes["header_#{key}"] = top_box[:text] if top_box&.dig(:text)
          boxes["footer_#{key}"] = bottom_box[:text] if bottom_box&.dig(:text)
        end
      end
      header_footer = Models::HeaderFooter.new(
        margin_top: margin_mm(default_props[:margins][:top]),
        margin_bottom: margin_mm(default_props[:margins][:bottom]),
        margin_lr: margin_lr_mm(default_props[:margins]),
        header_offset: HEADER_FOOTER_OFFSET_MM,
        footer_offset: HEADER_FOOTER_OFFSET_MM,
        font_name: top&.dig(:font_name) || bottom&.dig(:font_name) || HEADER_FOOTER_FONT_NAME,
        font_size: top&.dig(:font_size) || bottom&.dig(:font_size) || HEADER_FOOTER_FONT_SIZE_PT,
        rule_width: top&.dig(:rule_width) || bottom&.dig(:rule_width) || HEADER_FOOTER_RULE_WIDTH_PT,
        header_template: header_template,
        footer_template: footer_template,
        page_margin_boxes: boxes.empty? ? nil : boxes
      )
      sequence = Models::PageSequence.new(
        role: 'body',
        header: top_boxes.length == 1 ? top&.dig(:text) : header_template,
        footer: bottom_boxes.length == 1 ? bottom&.dig(:text) : footer_template,
        header_align: top_boxes.length == 1 ? top&.dig(:align) : nil,
        footer_align: bottom_boxes.length == 1 ? bottom&.dig(:align) : nil
      )
      [header_footer, [sequence]]
    end

    def compose_margin_box_text(boxes)
      texts = boxes.filter_map { |box| box[:text] unless box[:text].to_s.empty? }
      texts.empty? ? nil : texts.join(' ')
    end

    def warn_on_conflicting_box_styles(top, bottom)
      return unless top && bottom

      [:font_name, :font_size, :rule_width].each do |key|
        next if top[key].nil? || bottom[key].nil? || top[key] == bottom[key]

        warning(:conflicting_margin_boxes,
                "the top and bottom margin boxes declare different #{key}; Arrolio has one header/footer style, " \
                'so the top box wins')
      end
    end

    # header_footer margins are plain millimetre numbers (Arrolio
    # multiplies them by MM_TO_PT). A margin CSS did not set falls back
    # to Arrolio's 72pt default.
    def margin_mm(length)
      points = length.nil? ? ARROLIO_DEFAULT_MARGIN_PT : parse_length(length)
      (points / MM_TO_PT).round(4)
    end

    def margin_lr_mm(margins)
      left = margin_mm(margins[:left])
      right = margin_mm(margins[:right])
      if (left - right).abs > 0.01
        warning(:asymmetric_margins,
                "left margin (#{left}mm) and right margin (#{right}mm) differ; " \
                'the Arrolio header_footer margin_lr uses the left margin')
      end
      left
    end

    # --- font faces -----------------------------------------------------

    def compile_font_manifest
      return nil if @stylesheet.font_faces.empty?

      families = {}
      faces = []
      @stylesheet.font_faces.each do |face|
        info = font_face_info(face)
        next unless info

        family = info.delete('family')
        variant = info.delete('variant')
        src = info.delete('src')
        (families[family] ||= {})[variant] = src if src
        faces << info.merge('family' => family, 'variant' => variant,
                            'src' => src).compact
      end
      return nil if families.empty? && faces.empty?

      { 'families' => families, 'faces' => faces }
    end

    def font_face_info(face)
      selector = '@font-face'
      info = { 'variant' => 'regular' }
      weight_bold = false
      style_italic = false
      face.declarations.each do |declaration|
        case declaration.property
        when 'font-family'
          name = strip_quotes(declaration.value.strip)
          if name.empty?
            unsupported_value(declaration, selector, 'font-family must name a family')
            return nil
          end
          info['family'] = name
        when 'src'
          url = declaration.value[/url\(\s*["']?([^"')]+)["']?\s*\)/i, 1]
          unless url
            unsupported_value(declaration, selector, 'expected url(...) in src')
            return nil
          end
          info['src'] = url
        when 'font-weight'
          info['weight'] = declaration.value.strip
          weight_bold = ['bold', '700', '800', '900'].include?(declaration.value.strip.downcase)
        when 'font-style'
          info['style'] = declaration.value.strip.downcase
          style_italic = ITALIC_STYLE_NAMES.include?(info['style'])
        when 'font-display'
          info['display'] = declaration.value.strip.downcase
        when 'font-stretch'
          info['stretch'] = declaration.value.strip.downcase
        when 'font-feature-settings'
          info['feature_settings'] = declaration.value.strip
        when 'unicode-range'
          info['unicode_range'] = declaration.value.strip
        else
          warning(:unsupported_declaration,
                  "#{declaration.property} is not supported in #{selector}",
                  line: declaration.line, selector: selector)
        end
      end
      unless info['family']
        warning(:unsupported_declaration, '@font-face requires font-family', line: face.line,
                                                                             selector: selector)
        return nil
      end
      info['variant'] = [('bold' if weight_bold), ('italic' if style_italic)].compact.join('_')
      info['variant'] = 'regular' if info['variant'].empty?
      info
    end

    # --- values ---------------------------------------------------------

    def length_to_points(value, declaration, selector)
      points = parse_length(value)
      return points unless points.nil?

      unsupported_value(declaration, selector, "expected a length, got #{value.strip.inspect}")
      nil
    end

    def parse_length(value)
      match = LENGTH_PATTERN.match(value.strip)
      return nil unless match

      match[1].to_f * LENGTH_FACTORS.fetch(match[2]&.downcase)
    end

    def strip_quotes(text)
      if text.length >= 2 && ((text.start_with?('"') && text.end_with?('"')) ||
                              (text.start_with?("'") && text.end_with?("'")))
        text[1...-1]
      else
        text
      end
    end

    def unsupported_value(declaration, selector, detail)
      warning(:unsupported_value, "#{declaration.property}: #{detail}",
              line: declaration.line, selector: selector)
    end

    def warning(code, message, line: nil, selector: nil)
      @diagnostics << Diagnostic.new(severity: :warning, code: code, message: message,
                                     line: line, selector: selector)
    end
  end
end
