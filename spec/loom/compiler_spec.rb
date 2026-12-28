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

    it 'diagnoses @page :first and @page :blank as unsupported page selectors' do
      result = compile('@page :first { margin-top: 40mm; } @page :blank { margin-top: 0; }')

      expect(codes(result)).to eq([:unsupported_page_selector, :unsupported_page_selector])
      expect(result.layout_spec.page_templates.keys).to eq(['body'])
    end

    it 'compiles a named page rule to a template inheriting the default page declarations' do
      result = compile('@page { size: A4; margin: 20mm; } @page cover { margin: 40mm; }')

      cover = result.layout_spec.page_templates['cover']
      expect(cover['page_size']).to eq('A4')
      expect(cover['margins']['top']).to eq('40mm')
    end

    it 'diagnoses a named+pseudo page selector' do
      result = compile('@page cover:left { margin: 10mm; }')

      expect(codes(result)).to eq([:unsupported_page_selector])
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
      result = compile(".body {\n  font-weight: bold;\n  string-set: chapter content();\n  page: cover;\n}")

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

    it 'diagnoses counter(pages)' do
      result = described_class.compile('@page { @bottom-center { content: counter(page) " / " counter(pages); } }')

      expect(codes(result)).to include(:unsupported_value)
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

    it 'warns when a second top margin box is ignored' do
      result = described_class.compile(<<~CSS)
        @page {
          @top-left { content: string(docidentifier); }
          @top-right { content: counter(page); }
        }
      CSS

      expect(codes(result)).to eq([:unsupported_margin_box])
      expect(result.flow_rules.page_sequences.first.header).to eq('{{docidentifier}}')
      expect(result.flow_rules.page_sequences.first.header_align).to eq('left')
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
end
