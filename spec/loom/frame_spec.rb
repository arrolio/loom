# frozen_string_literal: true

require 'spec_helper'
require 'json'

RSpec.describe Loom::Frame do
  let(:document) do
    Loom::Models::FrameDocument.new(
      schema: 'arrolio.frame_document',
      schema_version: '0.1.0',
      metadata: Loom::Models::FrameMetadata.new(title: 'Frame sample', language: 'en'),
      preferences: Loom::Models::FramePreferences.new(
        page_width: 595.276, page_height: 841.89, facing_pages: false, pages_per_spread: 1
      ),
      layers: [Loom::Models::FrameLayer.new(id: 'layer1', name: 'Text', visible: true)],
      paragraph_styles: [
        Loom::Models::FrameParagraphStyle.new(
          id: 'body', name: 'Body', font_family: 'Times-Roman', point_size: 11.0,
          leading: { 'fixed' => 13.2 }, justification: 'justify', space_after: 6.0,
          hyphenate: true, fill_color: 'black'
        ),
        Loom::Models::FrameParagraphStyle.new(
          id: 'heading', name: 'Heading', based_on: 'body', font_family: 'Times-Bold',
          point_size: 16.0, justification: 'left', keep_with_next: true
        )
      ],
      spreads: [
        Loom::Models::FrameSpread.new(
          id: 'spread1', name: 'Spread 1',
          pages: [
            Loom::Models::FramePage.new(
              id: 'p1', name: '1',
              bounds: { 'x' => 0.0, 'y' => 0.0, 'width' => 595.276, 'height' => 841.89 },
              margins: Loom::Models::FramePageMargins.new(
                top: 36.0, bottom: 36.0, left: 40.0, right: 40.0, columns: 2, column_gutter: 12.0
              )
            )
          ],
          items: [
            Loom::Models::FramePageItem.new(
              kind: 'text_frame', id: 'frame1', story_id: 'story1',
              bounds: { 'x' => 40.0, 'y' => 40.0, 'width' => 515.0, 'height' => 760.0 },
              next_frame: 'frame2'
            )
          ]
        )
      ],
      stories: [
        Loom::Models::FrameStory.new(
          id: 'story1',
          paragraphs: [
            Loom::Models::FrameParagraph.new(
              style_id: 'heading',
              runs: [{ 'type' => 'text', 'text' => 'Frame title', 'style_id' => nil }]
            ),
            Loom::Models::FrameParagraph.new(
              style_id: 'body',
              runs: [
                { 'type' => 'text', 'text' => 'Hello frame' },
                { 'type' => 'break' },
                { 'type' => 'text', 'text' => 'second line' }
              ]
            )
          ]
        )
      ],
      sections: [
        Loom::Models::FrameSection.new(
          id: 'sec1', name: 'Main', page_start: 'p1', page_ids: ['p1'],
          page_number_start: 1, page_number_style: 'arabic'
        )
      ]
    )
  end

  it 'round-trips the typed frame document through lutaml-model YAML' do
    yaml = document.to_yaml
    parsed = described_class.parse(yaml)
    expect(parsed.metadata.title).to eq('Frame sample')
    expect(parsed.paragraph_styles.map(&:id)).to eq(['body', 'heading'])
    expect(parsed.stories.first.paragraphs.length).to eq(2)
    expect(parsed.spreads.first.pages.first.margins.columns).to eq(2)
    expect(parsed.stories.first.paragraphs.first.runs.first['text']).to eq('Frame title')
  end

  # rubocop:disable RSpec/MultipleExpectations
  it 'compiles frame documents to layout spec, flow rules and stream events' do
    result = described_class.compile(document)
    expect(result.success?).to be(true)
    expect(result.errors).to eq([])

    layout = YAML.safe_load(result.layout_spec_yaml)
    expect(layout['default_page_template']).to eq('body')
    template = layout.dig('page_templates', 'body')
    expect(template['page_size']).to eq([595.276, 841.89])
    expect(template['margins']).to include('top' => 36.0, 'left' => 40.0)
    heading = layout.dig('styles', 'heading')
    expect(heading['font_name']).to eq('Times-Bold')
    expect(heading['font_size']).to eq(16.0)
    expect(heading['fill_color']).to eq('black')
    expect(heading['align']).to eq('left')
    body = layout.dig('styles', 'body')
    expect(body['align']).to eq('justify')
    expect(body['line_spacing']).to be_within(0.001).of(1.2)

    flow = YAML.safe_load(result.flow_rules_yaml)
    expect(flow['page_sequences'].first).to include('role' => 'body', 'footer' => '%d')

    events = result.flow_events_jsonl.lines.map { |line| JSON.parse(line) }
    expect(events.map { |event| event['protocol'] }).to all(eq(1))
    expect(events.map { |event| event['seq'] }).to eq((0...events.length).to_a)
    expect(events.map { |event| event['kind'] }).to eq(
      ['flow.document_start', 'flow.paragraph_start', 'flow.text_run', 'flow.paragraph_end', 'flow.paragraph_start',
       'flow.text_run', 'flow.inline_break', 'flow.text_run', 'flow.paragraph_end', 'flow.document_end']
    )
    expect(events.first.dig('payload', 'metadata', 'title')).to eq('Frame sample')
    expect(events[2].dig('payload', 'text')).to eq('Frame title')
    expect(events[6].dig('payload', 'kind')).to eq('line')

    expect(described_class.compile(document).flow_events_jsonl).to eq(result.flow_events_jsonl)
  end

  # rubocop:enable RSpec/MultipleExpectations

  it 'reports typed diagnostics for invalid frame documents' do
    invalid = Loom::Models::FrameDocument.new(
      schema: 'arrolio.frame_document', schema_version: '0.1.0',
      paragraph_styles: [
        Loom::Models::FrameParagraphStyle.new(id: 'body', name: 'Body', based_on: 'missing')
      ],
      spreads: [
        Loom::Models::FrameSpread.new(
          id: 'spread', name: 'Spread',
          items: [Loom::Models::FramePageItem.new(kind: 'text_frame', id: 'f1', story_id: 'nope')]
        )
      ]
    )
    result = described_class.compile(invalid)
    expect(result.success?).to be(false)
    codes = result.errors.map(&:code)
    expect(codes).to include('LOOM-FRAME-002', 'LOOM-FRAME-004')
  end

  describe Loom::Frame::Extensions do
    it 'maps, preserves and diagnoses vendor extensions' do
      compiled = described_class.compile_attributes(
        'axf:text-orientation' => 'upright',
        'axf:text-combine-horizontal' => 'digits 2',
        'axf:text-autospace' => 'ideograph-alpha ideograph-numeric',
        'axf:kerning-mode' => 'normal',
        'axf:punctuation-trim' => 'start end adjacent',
        'axf:kansuji-style' => 'traditional',
        'fox:alt-text' => 'Diagram',
        'pdf:Keywords' => 'arrolio, pdf',
        'axf:ruby' => 'base',
        'axf:not-real' => 'x',
        'color' => 'red'
      )
      expect(compiled[:properties]).to eq(
        text_orientation: 'upright', text_combine_upright: 'digits 2',
        text_autospace: true, font_kerning: true
      )
      expect(compiled[:extras]).to include(
        'axf__punctuation_trim' => ['start', 'end', 'adjacent'],
        'axf__kansuji_style' => 'traditional',
        'fox__alt_text' => 'Diagram',
        'pdf__Keywords' => 'arrolio, pdf'
      )
      expect(compiled[:diagnostics].map(&:code)).to eq(['LOOM-AXF-001', 'LOOM-AXF-001'])
      expect(compiled[:diagnostics].map(&:message)).to include(
        a_string_including('axf:ruby'), a_string_including('axf:not-real')
      )
      expect(described_class::AXF_NAMESPACE).to include('antennahouse.com')
    end

    it 'reports invalid mapped values' do
      compiled = described_class.compile_attributes(
        'axf:text-orientation' => 'bogus',
        'axf:text-autospace' => 'bogus',
        'axf:kerning-mode' => 'bogus'
      )
      expect(compiled[:properties]).to eq({})
      expect(compiled[:diagnostics].map(&:code)).to eq(['LOOM-AXF-002', 'LOOM-AXF-002', 'LOOM-AXF-002'])
    end
  end
end
