# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Loom::Compiler do
  def compile(css)
    described_class.compile(css)
  end

  def codes(result)
    result.diagnostics.map(&:code)
  end

  it 'compiles an empty stylesheet to a default body template and main flow' do
    result = compile('')

    expect(result.success?).to be(true)
    expect(result.layout_spec.default_page_template).to eq('body')
    expect(result.layout_spec.page_templates).to eq({ 'body' => {} })
    expect(result.layout_spec.flows).to eq({ 'main' => { 'region' => 'body', 'default_style_id' => 'body' } })
    expect(result.flow_rules).to be_nil
  end

  describe '@page' do
    it 'compiles size and a symmetric margin shorthand' do
      result = compile('@page { size: A4; margin: 26.5mm 25.5mm; }')

      template = result.layout_spec.page_templates['body']
      expect(template).to eq(
        'page_size' => 'A4',
        'margins' => { 'top' => '26.5mm', 'bottom' => '26.5mm', 'left' => '25.5mm', 'right' => '25.5mm' }
      )
      expect(codes(result)).to be_empty
    end

    it 'expands 1, 2, 3 and 4 margin values' do
      one = compile('@page { margin: 10mm; }').layout_spec.page_templates.dig('body', 'margins')
      three = compile('@page { margin: 1mm 2mm 3mm; }').layout_spec.page_templates.dig('body', 'margins')

      expect(one.values).to eq(['10mm', '10mm', '10mm', '10mm'])
      expect(three).to eq('top' => '1mm', 'right' => '2mm', 'bottom' => '3mm', 'left' => '2mm')
    end

    it 'applies a later side declaration over the shorthand' do
      result = compile('@page { margin: 26.5mm 25.5mm; margin-left: 30mm; }')

      expect(result.layout_spec.page_templates.dig('body', 'margins', 'left')).to eq('30mm')
      expect(result.layout_spec.page_templates.dig('body', 'margins', 'top')).to eq('26.5mm')
    end

    it 'compiles a landscape named size to an explicit swapped point pair' do
      result = compile('@page { size: A4 landscape; }')

      expect(result.layout_spec.page_templates.dig('body', 'page_size')).to eq([841.89, 595.276])
    end

    it 'maps explicit dimensions matching A4 to the A4 named size' do
      result = compile('@page { size: 210mm 297mm; }')

      expect(result.layout_spec.page_templates.dig('body', 'page_size')).to eq('A4')
    end

    it 'compiles an explicit unknown size to a rounded point pair' do
      result = compile('@page { size: 148mm 210mm; }')

      expect(result.layout_spec.page_templates.dig('body', 'page_size')).to eq([419.53, 595.28])
    end

    it 'maps @page :right to the odd template and @page :left to the even template' do
      result = compile(<<~CSS)
        @page { size: A4; margin: 20mm; }
        @page :right { margin-left: 30mm; }
        @page :left { margin-right: 30mm; }
      CSS

      spec = result.layout_spec
      expect(spec.odd_page_template).to eq('right')
      expect(spec.even_page_template).to eq('left')
      expect(spec.page_templates.dig('right', 'margins', 'left')).to eq('30mm')
      expect(spec.page_templates.dig('right', 'margins', 'top')).to eq('20mm')
      expect(spec.page_templates.dig('left', 'margins', 'right')).to eq('30mm')
    end

    it 'compiles @page :first and @page :blank into dedicated templates' do
      result = compile('@page { margin: 20mm; } @page :first { margin-top: 40mm; } @page :blank { margin-top: 0; }')

      spec = result.layout_spec
      expect(spec.first_page_template).to eq('first')
      expect(spec.page_templates.dig('first', 'margins', 'top')).to eq('40mm')
      expect(spec.page_templates.dig('blank', 'margins', 'top')).to eq('0')
      expect(spec.page_templates.dig('blank', 'margins', 'bottom')).to eq('20mm')
      expect(spec.page_selectors.map { |entry| entry['pseudo'] }).to include('first', 'blank')
    end

    it 'compiles a named page rule to a template inheriting the default page declarations' do
      result = compile('@page { size: A4; margin: 20mm; } @page cover { margin: 40mm; }')

      cover = result.layout_spec.page_templates['cover']
      expect(cover['page_size']).to eq('A4')
      expect(cover['margins']['top']).to eq('40mm')
    end

    it 'compiles a named+pseudo page selector into a combined template' do
      result = compile('@page { margin: 20mm; } @page cover:first { margin: 10mm; }')

      spec = result.layout_spec
      expect(spec.page_templates.dig('cover_first', 'margins', 'top')).to eq('10mm')
      expect(spec.page_templates.key?('cover')).to be(true)
      expect(spec.page_selectors.first).to include('name' => 'cover', 'pseudo' => 'first',
                                                   'template' => 'cover_first')
      expect(codes(result)).to eq([])
    end

    it 'compiles @page :nth() selectors into keyed templates' do
      result = compile('@page :nth(2n+1) { margin-bottom: 15mm; }')

      expect(result.layout_spec.page_templates.dig('nth_2n_1', 'margins', 'bottom')).to eq('15mm')
      expect(result.layout_spec.page_selectors.first['pseudo']).to eq('nth(2n+1)')
    end

    it 'warns about declarations it cannot express in @page' do
      result = compile('@page { background: white; }')

      expect(codes(result)).to eq([:unsupported_declaration])
      expect(result.diagnostics.first.selector).to eq('@page')
    end
  end

  describe 'style rules' do
    it 'maps element selectors onto the built-in arrolio style ids' do
      result = compile('body { font-size: 11pt; } h1 { font-size: 14pt; } p { margin-bottom: 8pt; }')

      expect(result.layout_spec.styles.keys).to eq(['body', 'heading_1'])
      expect(result.layout_spec.styles.dig('body', 'font_size')).to eq(11.0)
      expect(result.layout_spec.styles.dig('body', 'margin_bottom')).to eq(8.0)
      expect(result.layout_spec.styles.dig('heading_1', 'font_size')).to eq(14.0)
    end

    it 'maps .class and #id selectors to style ids, converting hyphens to underscores' do
      result = compile('.section-body-2 { margin-left: 12pt; } #cover_title { font-size: 16pt; }')

      expect(result.layout_spec.styles.keys).to eq(['section_body_2', 'cover_title'])
    end

    it 'merges rules for the same style in source order' do
      result = compile('.body { font-size: 10pt; } .body { font-size: 11pt; }')

      expect(result.layout_spec.styles.dig('body', 'font_size')).to eq(11.0)
    end

    it 'diagnoses an unsupported selector and skips it' do
      result = compile('div > p { font-size: 11pt; } .body { font-size: 11pt; }')

      expect(codes(result)).to eq([:unsupported_selector])
      expect(result.layout_spec.styles.keys).to eq(['body'])
    end

    it 'warns when an unknown element selector becomes a custom style id' do
      result = compile('aside { font-size: 9pt; }')

      expect(codes(result)).to eq([:unknown_element_selector])
      expect(result.layout_spec.styles.dig('aside', 'font_size')).to eq(9.0)
    end

    it 'compiles typography properties' do
      result = compile(<<~CSS)
        .body {
          font-family: "Times New Roman", serif;
          font-size: 12pt;
          line-height: 1.5;
          text-align: justify;
          vertical-align: bottom;
          color: #112233;
          letter-spacing: 0.5pt;
          word-spacing: 1pt;
          text-decoration: underline;
          text-transform: uppercase;
          hyphens: auto;
          orphans: 2;
          widows: 3;
        }
      CSS

      styles = result.layout_spec.styles['body']
      expect(styles).to include(
        'font_name' => 'Times New Roman', 'font_size' => 12.0, 'line_spacing' => 1.5,
        'align' => 'justify', 'valign' => 'bottom', 'fill_color' => '#112233',
        'character_spacing' => 0.5, 'word_spacing' => 1.0, 'underline' => true,
        'text_transform' => 'uppercase', 'hyphenate' => true, 'orphans' => 2, 'widows' => 3
      )
      expect(codes(result)).to be_empty
    end

    it 'compiles page-break and keep declarations' do
      result = compile(<<~CSS)
        .heading_1 { break-before: page; break-after: page; break-inside: avoid; }
        .caption_label { break-after: avoid; }
      CSS

      expect(result.layout_spec.styles['heading_1'])
        .to include('page_break_before' => true, 'page_break_after' => true, 'keep_together' => true)
      expect(result.layout_spec.styles['caption_label']).to include('keep_with_next' => true)
    end

    it 'compiles --loom-parent as the arrolio style parent' do
      result = compile('.body { font-size: 11pt; } ' \
                       '.note_label { --loom-parent: body; font-family: Helvetica-Oblique; }')

      expect(result.layout_spec.styles['note_label']).to include('parent' => 'body')
    end

    it 'diagnoses unsupported declarations with the selector and line' do
      result = compile(".body {\n  text-shadow: 0 0 1px black;\n  string-set: chapter content();\n  page: cover;\n}")

      expect(codes(result)).to eq([:unsupported_declaration, :unsupported_declaration, :unsupported_declaration])
      expect(result.diagnostics.map(&:line)).to eq([2, 3, 4])
      expect(result.diagnostics.map(&:selector)).to eq(['.body', '.body', '.body'])
    end

    it 'diagnoses a generic font family' do
      result = compile('.body { font-family: sans-serif; }')

      expect(codes(result)).to eq([:unsupported_value])
      expect(result.layout_spec.styles['body']).not_to have_key('font_name')
    end

    it 'diagnoses a line-height in absolute units' do
      result = compile('.body { line-height: 14pt; }')

      expect(codes(result)).to eq([:unsupported_value])
    end

    it 'converts percentage line-height to a ratio' do
      result = compile('.body { line-height: 150%; }')

      expect(result.layout_spec.styles.dig('body', 'line_spacing')).to eq(1.5)
    end

    it 'converts mm margins on styles to points' do
      result = compile('.body { margin-top: 5mm; }')

      expect(result.layout_spec.styles.dig('body', 'margin_top')).to be_within(0.001).of(14.173)
    end
  end

  describe 'margin boxes' do
    let(:css) do
      <<~CSS
        @page {
          size: A4;
          margin: 26.5mm 25.5mm;
          @top-right {
            content: string(docidentifier);
            font-family: Helvetica;
            font-size: 9pt;
            height: 18mm;
            border-bottom: 0.5pt solid black;
          }
          @bottom-center {
            content: counter(page);
            font-family: Helvetica;
            font-size: 9pt;
            height: 18mm;
          }
        }
      CSS
    end

    it 'compiles margin boxes into the header_footer config and region extents' do
      result = described_class.compile(css)
      header_footer = result.layout_spec.header_footer

      expect(header_footer.margin_top).to eq(26.5)
      expect(header_footer.margin_bottom).to eq(26.5)
      expect(header_footer.margin_lr).to eq(25.5)
      expect(header_footer.font_name).to eq('Helvetica')
      expect(header_footer.font_size).to eq(9.0)
      expect(header_footer.rule_width).to eq(0.5)
      expect(header_footer.header_offset).to eq(4.0)
      expect(result.layout_spec.page_templates.dig('body', 'region_extents'))
        .to eq('before' => '18mm', 'after' => '18mm')
      expect(codes(result)).to be_empty
    end

    it 'compiles margin boxes into flow_rules page_sequences with arrolio placeholders' do
      result = described_class.compile(css)
      sequence = result.flow_rules.page_sequences.first

      expect(sequence.role).to eq('body')
      expect(sequence.header).to eq('{{docidentifier}}')
      expect(sequence.header_align).to eq('right')
      expect(sequence.footer).to eq('%d')
      expect(sequence.footer_align).to eq('center')
      expect(result.flow_rules_yaml).to include('page_sequences:')
    end

    it 'concatenates literal strings with counter(page) and string()' do
      result = described_class.compile(<<~CSS)
        @page { @bottom-right { content: "Page " counter(page) " of "; } }
      CSS

      expect(result.flow_rules.page_sequences.first.footer).to eq('Page %d of ')
    end

    it 'compiles counter(pages) and element() tokens' do
      result = described_class.compile(<<~CSS)
        @page { @bottom-center { content: counter(page) " / " counter(pages); }
                @top-left { content: element(footer); } }
      CSS

      expect(codes(result)).to eq([])
      expect(result.flow_rules.page_sequences.first.footer).to eq('%d / %p')
      expect(result.flow_rules.page_sequences.first.header).to eq('{{element:footer}}')
    end

    it 'diagnoses a corner margin box and keeps the supported box' do
      result = described_class.compile(<<~CSS)
        @page {
          @top-left-corner { content: "x"; }
          @top-center { content: string(docidentifier); }
        }
      CSS

      expect(codes(result)).to eq([:unsupported_margin_box])
      expect(result.flow_rules.page_sequences.first.header).to eq('{{docidentifier}}')
    end

    it 'combines multiple top margin boxes into a running header template' do
      result = described_class.compile(<<~CSS)
        @page {
          @top-left { content: string(docidentifier); }
          @top-right { content: counter(page); }
        }
      CSS

      expect(codes(result)).to eq([])
      expect(result.layout_spec.header_footer.header_template).to eq('{{docidentifier}} %d')
      expect(result.flow_rules.page_sequences.first.header).to eq('{{docidentifier}} %d')
    end

    it 'warns when the two boxes disagree on the font' do
      result = described_class.compile(<<~CSS)
        @page {
          @top-center { content: string(title); font-size: 9pt; }
          @bottom-center { content: counter(page); font-size: 8pt; }
        }
      CSS

      expect(codes(result)).to eq([:conflicting_margin_boxes])
      expect(result.layout_spec.header_footer.font_size).to eq(9.0)
    end

    it 'ignores margin boxes on a non-default @page rule with a diagnostic' do
      result = described_class.compile(<<~CSS)
        @page { margin: 20mm; }
        @page :left { @top-center { content: string(title); } }
      CSS

      expect(codes(result)).to eq([:unsupported_margin_box])
      expect(result.flow_rules).to be_nil
    end

    it 'does not emit header/footer when the margin box has content: none' do
      result = described_class.compile('@page { @top-center { content: none; } }')

      expect(result.flow_rules).to be_nil
      expect(result.layout_spec.header_footer).to be_nil
    end
  end

  describe 'SOTA CSS Paged Media coverage' do
    it 'parses @font-face descriptors into the font manifest' do
      result = compile(<<~CSS)
        @font-face {
          font-family: "Y";
          src: url("y.woff2") format("woff2");
          font-weight: 700;
          font-style: italic;
          font-display: swap;
          font-stretch: condensed;
          font-feature-settings: "liga" 1;
          unicode-range: U+0000-00FF;
        }
      CSS
      expect(codes(result)).to eq([])
      manifest = result.layout_spec.font_manifest
      expect(manifest['families']).to eq('Y' => { 'bold_italic' => 'y.woff2' })
      expect(manifest['faces'].first).to include(
        'family' => 'Y', 'variant' => 'bold_italic', 'src' => 'y.woff2',
        'weight' => '700', 'style' => 'italic', 'display' => 'swap',
        'stretch' => 'condensed', 'feature_settings' => '"liga" 1',
        'unicode_range' => 'U+0000-00FF'
      )
    end

    it 'unwraps @media print and evaluates @supports conditions' do
      result = compile(<<~CSS)
        @media print { .supported { color: #123456; } }
        @media screen { .screen { color: red; } }
        @supports (color: red) { .ok { color: #123456; } }
        @supports (display: grid) { .grid { color: #abcdef; } }
      CSS
      expect(result.layout_spec.styles.dig('supported', 'fill_color')).to eq('#123456')
      expect(result.layout_spec.styles.key?('screen')).to be(false)
      expect(result.layout_spec.styles.dig('ok', 'fill_color')).to eq('#123456')
      expect(result.layout_spec.styles.key?('grid')).to be(false)
      expect(codes(result)).to include(:unsupported_media, :unsupported_supports)
    end

    it 'compiles expanded typography and logical style properties' do # rubocop:disable RSpec/ExampleLength
      result = compile(<<~CSS)
        .mixed {
          writing-mode: vertical-rl;
          text-orientation: upright;
          text-combine-upright: digits 2;
          font-weight: bold;
          font-style: italic;
          background-color: #eeeeee;
          border: 1pt solid black;
          text-decoration: line-through;
          float: footnote;
          position: running(header);
          ruby-position: over;
          ruby-align: center;
          text-emphasis: dot red;
          margin-inline-start: 10pt;
          margin-inline-end: 4pt;
          padding-block-start: 2pt;
          padding-block-end: 3pt;
          margin-inline: 5pt 9pt;
          padding-block: 2pt;
          display: table;
        }
      CSS
      expect(codes(result)).to eq([])
      style = result.layout_spec.styles['mixed']
      expect(style).to include(
        'writing_mode' => 'tb_rl', 'text_orientation' => 'upright',
        'text_combine_upright' => 'digits 2', 'font_weight' => 'bold',
        'font_style' => 'italic', 'background_color' => '#eeeeee',
        'border' => '1pt solid black', 'text_decoration' => 'line-through',
        'float' => 'footnote', 'position' => 'running(header)',
        'ruby_position' => 'over', 'ruby_align' => 'center',
        'text_emphasis' => 'dot red', 'margin_inline_start' => 5.0,
        'margin_inline_end' => 9.0, 'padding_block_start' => 2.0,
        'padding_block_end' => 2.0
      )
    end

    it 'compiles page writing-mode and columns' do
      result = compile(<<~CSS)
        @page { writing-mode: vertical-rl; column-count: 2; column-gap: 12pt;
                column-rule: 0.5pt dashed red; }
      CSS
      expect(codes(result)).to eq([])
      template = result.layout_spec.page_templates['body']
      expect(template['writing_mode']).to eq('tb_rl')
      expect(template['columns']).to include('count' => 2, 'gap' => 12.0)
      expect(template['columns']['rule']).to include('width' => 0.5, 'style' => 'dashed',
                                                     'color' => 'red')
    end
  end

  describe Loom::Author do
    it 'builds a LayoutSpec document for vertical, layers and annotation lanes' do
      document = described_class.build do |author|
        author.page_template(:body, page_size: 'A4', writing_mode: 'tb_rl',
                                    furniture: { 'fish_tail' => { 'position' => 'both' } })
        author.annotation_lane(:pron, lane: 'over', size_ratio: 0.5, gap: 2)
        author.layer(id: 'notes', name: 'Notes', default: false)
        author.cover_logo(width_mm: 35.0)
      end
      yaml = document.to_yaml
      data = YAML.safe_load(yaml)
      expect(data['page_templates'].dig('body', 'writing_mode')).to eq('tb_rl')
      expect(data['annotation_lanes']['pron']).to include('lane' => 'over', 'size_ratio' => 0.5)
      expect(data['layers'].first).to include('id' => 'notes', 'default' => false)
      expect(data['cover_logo']['width_mm']).to eq(35.0)
    end
  end
end
