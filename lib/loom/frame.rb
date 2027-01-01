# frozen_string_literal: true

module Loom
  # Frame/story authoring mode: typed frame documents compile to Arrolio
  # LayoutSpec/flow rules and `arrolio.layout_stream` v1 event streams.
  module Frame
    autoload :Compiler, 'loom/frame/compiler'
    autoload :Extensions, 'loom/frame/extensions'
    autoload :Idml, 'loom/frame/idml'
    autoload :Streaming, 'loom/frame/streaming'
    autoload :Result, 'loom/frame/result'

    module_function

    # Parses a frame document from YAML/JSON text into a Models::FrameDocument.
    def parse(text)
      Models::FrameDocument.from_yaml(text)
    end

    # Compiles a Models::FrameDocument (or YAML/JSON string) to a Result.
    def compile(document)
      document = parse(document) if document.is_a?(String)
      Compiler.compile(document)
    end

    # Emits `arrolio.layout_stream` v1 JSON Lines for a frame document story.
    def stream_events(document, story_id: nil)
      document = parse(document) if document.is_a?(String)
      Streaming.events(document, story_id: story_id)
    end
  end
end
