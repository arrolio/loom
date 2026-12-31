# frozen_string_literal: true

module Loom
  module Css
    # Recursive-descent parser for the CSS Paged Media subset Loom
    # compiles: style rules, @page rules with nested margin-box at-rules,
    # and declarations. Comments are skipped wherever whitespace is
    # allowed; anything outside the subset is reported as a Diagnostic
    # instead of failing the parse.
    class Parser
      MARGIN_BOXES = [
        'top-left-corner', 'top-left', 'top-center', 'top-right', 'top-right-corner',
        'bottom-left-corner', 'bottom-left', 'bottom-center', 'bottom-right', 'bottom-right-corner',
        'left-top', 'left-middle', 'left-bottom', 'right-top', 'right-middle', 'right-bottom'
      ].freeze

      def self.parse(source)
        new(source).parse
      end

      def initialize(source)
        @source = source.to_s
        @pos = 0
        @line = 1
        @diagnostics = []
        @font_faces = []
      end

      def parse
        @rules = []
        @page_rules = []

        loop do
          skip_space_and_comments
          break if eof?

          if peek == '@'
            page_rule = parse_at_rule
            @page_rules << page_rule if page_rule
          else
            @rules.concat(parse_style_rule)
          end
        end

        Stylesheet.new(rules: @rules.freeze, page_rules: @page_rules.freeze,
                       font_faces: @font_faces.freeze,
                       diagnostics: @diagnostics.freeze)
      end

      SUPPORTED_PROPERTIES = [
        'font-family', 'font-size', 'font-weight', 'font-style', 'color',
        'background-color', 'text-align', 'text-indent', 'text-decoration',
        'text-transform', 'letter-spacing', 'word-spacing', 'margin',
        'padding', 'margin-top', 'margin-right', 'margin-bottom',
        'margin-left', 'margin-inline', 'margin-block',
        'margin-inline-start', 'margin-inline-end', 'margin-block-start',
        'margin-block-end', 'padding-top', 'padding-right', 'padding-bottom',
        'padding-left', 'padding-inline', 'padding-block', 'line-height',
        'break-before', 'break-after', 'break-inside', 'orphans', 'widows',
        'hyphens', 'writing-mode', 'text-orientation', 'text-combine-upright',
        'float', 'position', 'ruby-position', 'ruby-align', 'text-emphasis',
        'column-count', 'columns', 'column-gap', 'column-rule', 'display'
      ].freeze

      SUPPORTED_DISPLAY_VALUES = [
        'block', 'inline', 'inline-block', 'list-item', 'table',
        'table-row', 'table-cell', 'table-row-group', 'table-header-group',
        'table-footer-group', 'none'
      ].freeze

      private

      def parse_at_rule
        line = @line
        name = read_at_keyword

        case name
        when 'page' then parse_page_rule(line)
        when 'font-face'
          parse_font_face(line)
          nil
        when 'media'
          parse_media_rule(line)
          nil
        when 'supports'
          parse_supports_rule(line)
          nil
        else
          warning(:unsupported_at_rule, "@#{name} is not supported by the CSS subset", line: line)
          skip_at_rule_tail
          nil
        end
      end

      def parse_font_face(line)
        read_until_any(['{', '}'])
        unless peek == '{'
          error(:syntax_error, "expected '{' after @font-face", line: line)
          advance if peek == '}'
          return nil
        end

        advance
        declarations = parse_declaration_block(line)
        face = Css::FontFace.new(declarations: declarations.freeze, line: line)
        @font_faces << face
        face
      end

      def parse_media_rule(line)
        prelude = read_until_any(['{', '}']).strip
        unless peek == '{'
          error(:syntax_error, "expected '{' after @media #{prelude}".rstrip, line: line)
          advance if peek == '}'
          return nil
        end

        body = read_balanced_block_body(line)
        return nil unless body

        media = prelude.downcase
        if ['print', 'all'].include?(media)
          merge_nested_stylesheet(Parser.parse(body))
        else
          warning(:unsupported_media,
                  "@media #{prelude} is not print; block ignored", line: line)
        end
      end

      def parse_supports_rule(line)
        prelude = read_until_any(['{', '}']).strip
        unless peek == '{'
          error(:syntax_error, "expected '{' after @supports #{prelude}".rstrip, line: line)
          advance if peek == '}'
          return nil
        end

        body = read_balanced_block_body(line)
        return nil unless body

        if supports_match?(prelude)
          merge_nested_stylesheet(Parser.parse(body))
        else
          warning(:unsupported_supports,
                  "unsupported @supports condition #{prelude}; block ignored", line: line)
        end
      end

      def supports_match?(prelude)
        match = prelude.strip.match(/\A\(\s*([a-z-]+)\s*:\s*([^)]+)\)\z/i)
        return false unless match

        property = match[1].downcase
        return false unless SUPPORTED_PROPERTIES.include?(property)
        return SUPPORTED_DISPLAY_VALUES.include?(match[2].strip.downcase) if property == 'display'

        true
      end

      def merge_nested_stylesheet(nested)
        nested.rules.each { |rule| @rules << rule }
        nested.page_rules.each { |rule| @page_rules << rule }
        nested.font_faces.each { |face| @font_faces << face }
        @diagnostics.concat(nested.diagnostics)
      end

      def read_balanced_block_body(start_line)
        advance
        depth = 1
        text = +''
        until eof?
          char = peek
          if ['"', "'"].include?(char)
            text << read_string
            next
          elsif char == '{'
            depth += 1
            text << char
            advance
          elsif char == '}'
            depth -= 1
            advance
            break if depth.zero?

            text << char
          else
            text << char
            advance
          end
        end
        if depth.positive?
          error(:syntax_error, 'unterminated block', line: start_line)
          return nil
        end
        text
      end

      # Cursor sits right after the "@page" keyword. Reads the optional
      # page-selector prelude, the declarations, and the nested
      # margin-box at-rules.
      def parse_page_rule(line)
        prelude = read_until_any(['{', '}']).strip
        unless peek == '{'
          error(:syntax_error, "expected '{' after @page #{prelude}".rstrip, line: line)
          advance if peek == '}'
          return nil
        end

        advance
        declarations, margin_boxes = parse_page_block(line)
        name, pseudo = split_page_selector(prelude)

        PageRule.new(name: name, pseudo: pseudo, declarations: declarations.freeze,
                     margin_boxes: margin_boxes.freeze, line: line)
      end

      def split_page_selector(prelude)
        return [nil, nil] if prelude.empty?

        colon = prelude.index(':')
        return [prelude, nil] unless colon

        name = prelude[0...colon].strip
        pseudo = prelude[(colon + 1)..].strip
        [name.empty? ? nil : name, pseudo.empty? ? nil : pseudo.to_sym]
      end

      def parse_page_block(page_line)
        declarations = []
        margin_boxes = []

        loop do
          skip_space_and_comments
          if eof?
            error(:syntax_error, 'unterminated @page block', line: page_line)
            break
          end
          if peek == '}'
            advance
            break
          end

          if peek == '@'
            parse_page_at_rule(margin_boxes)
          else
            declaration = parse_declaration
            declarations << declaration if declaration
          end
        end

        [declarations, margin_boxes]
      end

      def parse_page_at_rule(margin_boxes)
        box_line = @line
        box_name = read_at_keyword
        if MARGIN_BOXES.include?(box_name)
          margin_boxes << parse_margin_box(box_name, box_line)
        else
          warning(:unsupported_margin_box, "@#{box_name} is not a supported margin box", line: box_line)
          skip_at_rule_tail
        end
      end

      def parse_margin_box(name, line)
        skip_space_and_comments
        unless peek == '{'
          error(:syntax_error, "expected '{' after @#{name}", line: line)
          skip_at_rule_tail
          return MarginBox.new(name: name, declarations: [].freeze, line: line)
        end

        advance
        declarations = parse_declaration_block(line)
        MarginBox.new(name: name, declarations: declarations.freeze, line: line)
      end

      # Parses declarations up to and including the closing brace.
      def parse_declaration_block(block_line)
        declarations = []

        loop do
          skip_space_and_comments
          if eof?
            error(:syntax_error, 'unterminated block', line: block_line)
            break
          end
          if peek == '}'
            advance
            break
          end

          declaration = parse_declaration
          declarations << declaration if declaration
        end

        declarations
      end

      def parse_declaration
        line = @line
        text = read_until_any([';', '}']).strip
        advance if peek == ';'
        return nil if text.empty?

        property, value = text.split(':', 2)
        if value.nil?
          error(:syntax_error, "expected 'property: value' but got #{text.inspect}", line: line)
          return nil
        end

        property = property.strip.downcase
        value = value.strip
        if (match = value.match(/\s*!important\z/i))
          warning(:ignored_important,
                  "'!important' is ignored; source order decides the cascade", line: line)
          value = value[0...match.begin(0)].rstrip
        end
        return nil if property.empty? || value.empty?

        Declaration.new(property: property, value: value, line: line)
      end

      def parse_style_rule
        line = @line
        selector_list = read_until_any(['{', '}']).strip
        unless peek == '{'
          error(:syntax_error, "expected '{' after selector #{selector_list.inspect}", line: line)
          advance if peek == '}'
          return []
        end

        advance
        declarations = parse_declaration_block(line)
        selectors = split_top_level(selector_list, ',')

        if selectors.empty?
          error(:syntax_error, 'empty selector list', line: line)
          return []
        end

        selectors.map do |selector|
          StyleRule.new(selector: selector, declarations: declarations.freeze, line: line)
        end
      end

      def split_top_level(text, separator)
        parts = []
        current = +''
        depth = 0
        index = 0

        while index < text.length
          char = text[index]
          if ['"', "'"].include?(char)
            index = copy_string_literal(text, index, current)
            next
          end

          depth += 1 if ['(', '['].include?(char)
          depth -= 1 if [')', ']'].include?(char) && depth.positive?
          if char == separator && depth.zero?
            append_selector_part(parts, current)
            current = +''
          else
            current << char
          end
          index += 1
        end
        append_selector_part(parts, current)
        parts
      end

      def append_selector_part(parts, text)
        stripped = text.strip
        parts << stripped unless stripped.empty?
      end

      # Copies a quoted string literal verbatim from +text+ starting at
      # +index+; returns the index just past the closing quote.
      def copy_string_literal(text, index, target)
        quote = text[index]
        target << quote
        index += 1
        while index < text.length
          inner = text[index]
          target << inner
          index += 1
          if inner == '\\' && index < text.length
            target << text[index]
            index += 1
          elsif inner == quote
            break
          end
        end
        index
      end

      def eof?
        @pos >= @source.length
      end

      def peek(offset = 0)
        @source[@pos + offset]
      end

      def advance(count = 1)
        count.times do
          break if eof?

          @line += 1 if @source[@pos] == "\n"
          @pos += 1
        end
      end

      def skip_space_and_comments
        loop do
          advance while !eof? && peek.match?(/\s/)
          break unless peek == '/' && peek(1) == '*'

          skip_comment
        end
      end

      def skip_comment
        comment_line = @line
        advance(2)
        until eof?
          if peek == '*' && peek(1) == '/'
            advance(2)
            return
          end
          advance
        end
        error(:syntax_error, 'unterminated comment', line: comment_line)
      end

      def read_at_keyword
        advance
        start = @pos
        advance while !eof? && peek.match?(/[A-Za-z0-9_-]/)
        @source[start...@pos].downcase
      end

      # Reads text up to any character in +stops+ (not consumed), skipping
      # over quoted strings, parenthesised groups and comments so a stop
      # character inside them does not terminate the read.
      def read_until_any(stops)
        text = +''
        depth = 0
        until eof?
          char = peek
          if ['"', "'"].include?(char)
            text << read_string
            next
          end
          if char == '/' && peek(1) == '*'
            text << ' '
            skip_comment
            next
          end

          depth += 1 if ['(', '['].include?(char)
          depth -= 1 if [')', ']'].include?(char) && depth.positive?
          break if depth.zero? && stops.include?(char)

          text << char
          advance
        end
        text
      end

      def read_string
        quote = peek
        start_line = @line
        text = quote.dup
        advance
        closed = false
        until eof?
          char = peek
          if char == '\\'
            text << char
            advance
            unless eof?
              text << peek
              advance
            end
            next
          end
          text << char
          advance
          if char == quote
            closed = true
            break
          end
        end
        error(:syntax_error, 'unterminated string', line: start_line) unless closed
        text
      end

      def skip_at_rule_tail
        loop do
          skip_space_and_comments
          break if eof?

          case peek
          when ';'
            advance
            break
          when '{'
            skip_balanced_block
            break
          else
            advance
          end
        end
      end

      def skip_balanced_block
        start_line = @line
        advance
        depth = 1
        until eof? || depth.zero?
          char = peek
          if ['"', "'"].include?(char)
            read_string
            next
          end
          depth += 1 if char == '{'
          depth -= 1 if char == '}'
          advance
        end
        error(:syntax_error, 'unterminated block', line: start_line) unless depth.zero?
      end

      def error(code, message, line:)
        diagnostic(code, message, line: line, severity: :error)
      end

      def warning(code, message, line:)
        diagnostic(code, message, line: line, severity: :warning)
      end

      def diagnostic(code, message, line:, severity:)
        @diagnostics << Diagnostic.new(severity: severity, code: code, message: message, line: line)
      end
    end
  end
end
