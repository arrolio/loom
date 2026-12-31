# frozen_string_literal: true

module Loom
  # Structured authoring surface for LayoutSpec fields CSS cannot express
  # directly: vertical/RTL writing modes, annotation lanes, visibility
  # layers, cover image entries and classical furniture. Model output is
  # serialized by lutaml-model through Models::LayoutSpecDocument.
  class Author
    def self.build(default_page_template: 'body', &block)
      author = new(default_page_template: default_page_template)
      block&.call(author)
      author.build
    end

    def initialize(default_page_template: 'body')
      @default_page_template = default_page_template.to_s
      @page_templates = {}
      @styles = {}
      @flows = {}
      @layers = []
      @annotation_lanes = {}
      @header_footer = nil
      @font_manifest = nil
      @cover_logo = nil
      @first_page_template = nil
      @odd_page_template = nil
      @even_page_template = nil
      @page_selectors = []
    end

    def page_template(name, **attrs)
      @page_templates[name.to_s] = stringify_keys(attrs)
      self
    end

    def style(name, **attrs)
      @styles[name.to_s.tr('-', '_')] = stringify_keys(attrs)
      self
    end

    def flow(name, **attrs)
      @flows[name.to_s] = stringify_keys(attrs)
      self
    end

    def layer(id:, name:, default: true, conditions: [])
      @layers << {
        'id' => id.to_s, 'name' => name.to_s,
        'default' => default ? true : false,
        'conditions' => Array(conditions).map(&:to_s)
      }
      self
    end

    def annotation_lane(kind, lane:, size_ratio: nil, gap: nil,
                        orientation: nil, collision: nil, allow_break: nil)
      attrs = { 'lane' => lane.to_s, 'size_ratio' => size_ratio,
                'gap' => gap, 'orientation' => orientation&.to_s,
                'collision' => collision&.to_s, 'allow_break' => allow_break }
      @annotation_lanes[kind.to_s] = attrs.compact
      self
    end

    def header_footer(**attrs)
      @header_footer = Models::HeaderFooter.new(**attrs.transform_keys(&:to_sym))
      self
    end

    def font_manifest(families:, faces: [])
      @font_manifest = { 'families' => stringify_keys(families),
                         'faces' => Array(faces).map { |face| stringify_keys(face) } }
      self
    end

    def cover_logo(**attrs)
      @cover_logo = stringify_keys(attrs)
      self
    end

    def page_sequence(first: nil, odd: nil, even: nil, selectors: [])
      @first_page_template = first&.to_s
      @odd_page_template = odd&.to_s
      @even_page_template = even&.to_s
      @page_selectors = Array(selectors).map { |entry| stringify_keys(entry) }
      self
    end

    def build
      @page_templates[@default_page_template] ||= {}
      Models::LayoutSpecDocument.new(
        default_page_template: @default_page_template,
        page_templates: @page_templates,
        odd_page_template: @odd_page_template,
        even_page_template: @even_page_template,
        first_page_template: @first_page_template,
        page_selectors: @page_selectors,
        header_footer: @header_footer,
        font_manifest: @font_manifest,
        cover_logo: @cover_logo,
        annotation_lanes: @annotation_lanes,
        layers: @layers,
        styles: @styles,
        flows: @flows
      )
    end

    private

    def stringify_keys(hash)
      hash.to_h { |key, value| [key.to_s, value] }
    end
  end
end
