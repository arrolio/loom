# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Loom::Frame::Idml do
  let(:document) do
    Loom::Models::FrameDocument.new(
      schema: 'arrolio.frame_document', schema_version: '0.1.0',
      metadata: Loom::Models::FrameMetadata.new(title: 'IDML sample', language: 'en'),
      preferences: Loom::Models::FramePreferences.new(page_width: 595.276, page_height: 841.89),
      layers: [Loom::Models::FrameLayer.new(id: 'layer1', name: 'Text', visible: true)],
      swatches: [
        Loom::Models::FrameSwatch.new(
          id: 'Color/Black', name: 'Black',
          color: { 'space' => 'cmyk', 'c' => 0.0, 'm' => 0.0, 'y' => 0.0, 'k' => 1.0 }
        )
      ],
      paragraph_styles: [
        Loom::Models::FrameParagraphStyle.new(id: 'ParagraphStyle/body', name: 'Body',
                                              font_family: 'Times-Roman', point_size: 11.0,
                                              leading: { 'fixed' => 13.2 }, fill_color: 'Color/Black'),
        Loom::Models::FrameParagraphStyle.new(id: 'ParagraphStyle/heading', name: 'Heading',
                                              based_on: 'ParagraphStyle/body', point_size: 16.0)
      ],
      character_styles: [
        Loom::Models::FrameCharacterStyle.new(id: 'CharacterStyle/em', name: 'Em', underline: true)
      ],
      spreads: [
        Loom::Models::FrameSpread.new(
          id: 'spread1', name: 'Spread 1',
          pages: [Loom::Models::FramePage.new(
            id: 'p1', name: '1',
            bounds: { 'x' => 0.0, 'y' => 0.0, 'width' => 595.276, 'height' => 841.89 },
            margins: Loom::Models::FramePageMargins.new(top: 36.0, bottom: 36.0, left: 40.0,
                                                        right: 40.0, columns: 1, column_gutter: 12.0)
          )],
          items: [
            Loom::Models::FramePageItem.new(
              kind: 'text_frame', id: 'frame1', story_id: 'story1',
              bounds: { 'x' => 40.0, 'y' => 40.0, 'width' => 515.0, 'height' => 760.0 }
            )
          ]
        )
      ],
      stories: [
        Loom::Models::FrameStory.new(
          id: 'story1',
          paragraphs: [
            Loom::Models::FrameParagraph.new(style_id: 'ParagraphStyle/heading',
                                             runs: [{ 'type' => 'text', 'text' => 'Heading' }]),
            Loom::Models::FrameParagraph.new(
              style_id: 'ParagraphStyle/body',
              runs: [{ 'type' => 'text', 'text' => 'Hello ', 'style_id' => 'CharacterStyle/em' },
                     { 'type' => 'break' },
                     { 'type' => 'text', 'text' => 'world' }]
            )
          ]
        )
      ]
    )
  end

  it 'exports deterministic IDML parts with mimetype and package parts' do
    parts = described_class.export(document)
    expect(parts['mimetype']).to eq(described_class::MIMETYPE)
    expect(parts.keys).to include(
      'designmap.xml', 'Resources/Styles.xml', 'Resources/Graphic.xml',
      'Spreads/Spread_spread1.xml', 'Stories/Story_story1.xml'
    )
    expect(parts['designmap.xml']).to include('IDML sample.indd')
    expect(parts['Resources/Styles.xml']).to include('ParagraphStyle/body')
    expect(parts['Spreads/Spread_spread1.xml']).to include('ParentStory="story1"')
    expect(parts['Stories/Story_story1.xml']).to include('<Content>Hello </Content>')
    expect(described_class.export(document)).to eq(parts)
  end

  # rubocop:disable-next RSpec/MultipleExpectations
  it 'round-trips a frame document through exported parts' do
    imported = described_class.import(described_class.export(document))
    expect(imported.metadata.title).to eq('IDML sample')
    expect(imported.metadata.language).to eq('en')
    expect(imported.layers.map(&:id)).to eq(['layer1'])
    expect(imported.swatches.first.color['space']).to eq('cmyk')
    expect(imported.paragraph_styles.map(&:id)).to eq(['ParagraphStyle/body', 'ParagraphStyle/heading'])
    expect(imported.paragraph_styles.first.leading).to eq('fixed' => 13.2)
    expect(imported.character_styles.map(&:id)).to eq(['CharacterStyle/em'])
    expect(imported.spreads.first.pages.first.bounds['width']).to be_within(0.001).of(595.276)
    expect(imported.spreads.first.items.first.story_id).to eq('story1')
    story = imported.stories.first
    expect(story.paragraphs.length).to eq(2)
    expect(story.paragraphs.last.runs.map { |run| run['type'] }).to eq(['text', 'break', 'text'])
    expect(story.paragraphs.last.runs.first['style_id']).to eq('CharacterStyle/em')
    expect(described_class.export(imported)).to eq(described_class.export(document))
  end

  it 'rejects missing or wrong mimetype' do
    expect { described_class.import({}) }.to raise_error(ArgumentError, /mimetype/)
    expect { described_class.import('mimetype' => 'application/zip') }
      .to raise_error(ArgumentError, /unexpected IDML mimetype/)
  end
end
