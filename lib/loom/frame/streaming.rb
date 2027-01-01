# frozen_string_literal: true

require 'json'

module Loom
  module Frame
    # Emits `arrolio.layout_stream` v1 FlowEvent JSON Lines from a frame
    # document story, matching the Arrolio Rust protocol envelopes
    # (`protocol`, `seq`, `kind`, `payload`, canonical sorted-key JSON).
    module Streaming
      PROTOCOL = 1

      module_function

      def events(document, story_id: nil)
        story = select_story(document, story_id)
        out = []
        seq = 0
        emit = lambda do |kind, payload|
          envelope = {
            'protocol' => PROTOCOL, 'seq' => seq, 'kind' => kind,
            'payload' => deep_sort(payload)
          }
          out << JSON.generate(deep_sort(envelope))
          seq += 1
        end

        emit.call('flow.document_start', { 'metadata' => metadata(document) })
        story&.paragraphs&.each do |paragraph|
          emit.call('flow.paragraph_start',
                    { 'style' => paragraph.style_id || 'body' }.compact)
          emit_runs(paragraph, emit)
          emit.call('flow.paragraph_end', {})
        end
        emit.call('flow.document_end', {})
        out
      end

      def select_story(document, story_id)
        stories = document.stories || []
        if story_id
          stories.find { |story| story.id == story_id }
        else
          stories.first
        end
      end

      def metadata(document)
        meta = document.metadata
        return {} unless meta

        {
          'title' => meta.title, 'author' => meta.author,
          'description' => meta.description, 'lang' => meta.language
        }.compact
      end

      def emit_runs(paragraph, emit)
        Array(paragraph.runs).each do |run|
          emit.call(*run_event(run))
        end
      end

      def run_event(run)
        hash = stringify_keys(run)
        type = hash['type'] || hash['kind'] || 'text'
        case type
        when 'break', 'br', 'line_break'
          ['flow.inline_break', { 'kind' => 'line' }]
        when 'tab'
          ['flow.text_run', { 'text' => "\t" }.compact]
        when 'note_ref'
          ['flow.note_ref',
           { 'id' => hash['note_id'] || hash['id'], 'marker' => hash['marker'] || '1',
             'body' => hash['body'] || '' }.compact]
        when 'anchored_item_ref', 'anchored'
          ['flow.text_run', { 'text' => "[#{hash['anchored_id'] || hash['id']}]" }]
        else
          payload = { 'text' => (hash['text'] || '').to_s }
          style_id = hash['style_id']
          payload['style'] = style_id if style_id
          ['flow.text_run', payload]
        end
      end

      def stringify_keys(value)
        case value
        when Hash
          value.each_with_object({}) { |(key, item), out| out[key.to_s] = stringify_keys(item) }
        else
          value
        end
      end

      def deep_sort(value)
        case value
        when Hash
          value.keys.map(&:to_s).sort.each_with_object({}) do |key, out|
            item = value.key?(key) ? value[key] : value[key.to_sym]
            out[key] = deep_sort(item)
          end
        when Array
          value.map { |item| deep_sort(item) }
        else
          value
        end
      end
    end
  end
end
