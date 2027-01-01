# frozen_string_literal: true

module Loom
  module Models
    # Typed frame/story document model for Loom's frame mode, mirroring the
    # Arrolio Rust `frame_document` contract. Serialization is entirely
    # lutaml-model (key_value YAML/JSON); no hand-rolled serializers.
    class FrameMetadata < Lutaml::Model::Serializable
      attribute :title, :string
      attribute :author, :string
      attribute :description, :string
      attribute :language, :string

      key_value do
        map 'title', to: :title
        map 'author', to: :author
        map 'description', to: :description
        map 'language', to: :language
      end
    end

    # FramePreferences frame-model value.
    class FramePreferences < Lutaml::Model::Serializable
      attribute :page_width, :float
      attribute :page_height, :float
      attribute :facing_pages, :boolean
      attribute :pages_per_spread, :integer

      key_value do
        map 'page_width', to: :page_width
        map 'page_height', to: :page_height
        map 'facing_pages', to: :facing_pages
        map 'pages_per_spread', to: :pages_per_spread
      end
    end

    # FrameLayer frame-model value.
    class FrameLayer < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :visible, :boolean
      attribute :locked, :boolean
      attribute :printable, :boolean
      attribute :conditions, :string, collection: true

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'visible', to: :visible
        map 'locked', to: :locked
        map 'printable', to: :printable
        map 'conditions', to: :conditions
      end
    end

    # FrameCondition frame-model value.
    class FrameCondition < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :visible, :boolean
      attribute :printable, :boolean

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'visible', to: :visible
        map 'printable', to: :printable
      end
    end

    # FrameSwatch frame-model value.
    class FrameSwatch < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :color, Lutaml::Model::Type::Value

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'color', to: :color
      end
    end

    # FrameGradientStop frame-model value.
    class FrameGradientStop < Lutaml::Model::Serializable
      attribute :position, :float
      attribute :color_id, :string
      attribute :opacity, :float

      key_value do
        map 'position', to: :position
        map 'color_id', to: :color_id
        map 'opacity', to: :opacity
      end
    end

    # FrameGradient frame-model value.
    class FrameGradient < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :kind, :string
      attribute :stops, FrameGradientStop, collection: true

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'kind', to: :kind
        map 'stops', to: :stops
      end
    end

    # FrameParagraphStyle frame-model value.
    class FrameParagraphStyle < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :based_on, :string
      attribute :font_family, :string
      attribute :font_style, :string
      attribute :point_size, :float
      attribute :leading, Lutaml::Model::Type::Value
      attribute :justification, :string
      attribute :left_indent, :float
      attribute :right_indent, :float
      attribute :first_line_indent, :float
      attribute :space_before, :float
      attribute :space_after, :float
      attribute :hyphenate, :boolean
      attribute :keep_with_next, :boolean
      attribute :keep_all_lines_together, :boolean
      attribute :fill_color, :string
      attribute :tabs, Lutaml::Model::Type::Value
      attribute :list, Lutaml::Model::Type::Value

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'based_on', to: :based_on
        map 'font_family', to: :font_family
        map 'font_style', to: :font_style
        map 'point_size', to: :point_size
        map 'leading', to: :leading
        map 'justification', to: :justification
        map 'left_indent', to: :left_indent
        map 'right_indent', to: :right_indent
        map 'first_line_indent', to: :first_line_indent
        map 'space_before', to: :space_before
        map 'space_after', to: :space_after
        map 'hyphenate', to: :hyphenate
        map 'keep_with_next', to: :keep_with_next
        map 'keep_all_lines_together', to: :keep_all_lines_together
        map 'fill_color', to: :fill_color
        map 'tabs', to: :tabs
        map 'list', to: :list
      end
    end

    # FrameCharacterStyle frame-model value.
    class FrameCharacterStyle < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :based_on, :string
      attribute :font_family, :string
      attribute :font_style, :string
      attribute :point_size, :float
      attribute :fill_color, :string
      attribute :underline, :boolean
      attribute :strike_thru, :boolean
      attribute :tracking, :float
      attribute :baseline_shift, :float
      attribute :no_break, :boolean

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'based_on', to: :based_on
        map 'font_family', to: :font_family
        map 'font_style', to: :font_style
        map 'point_size', to: :point_size
        map 'fill_color', to: :fill_color
        map 'underline', to: :underline
        map 'strike_thru', to: :strike_thru
        map 'tracking', to: :tracking
        map 'baseline_shift', to: :baseline_shift
        map 'no_break', to: :no_break
      end
    end

    # FrameObjectStyle frame-model value.
    class FrameObjectStyle < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :based_on, :string
      attribute :fill_color, :string
      attribute :stroke_color, :string
      attribute :stroke_weight, :float
      attribute :stroke_alignment, :string
      attribute :opacity, :float

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'based_on', to: :based_on
        map 'fill_color', to: :fill_color
        map 'stroke_color', to: :stroke_color
        map 'stroke_weight', to: :stroke_weight
        map 'stroke_alignment', to: :stroke_alignment
        map 'opacity', to: :opacity
      end
    end

    # FrameTableStyle frame-model value.
    class FrameTableStyle < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :based_on, :string
      attribute :header_cell_style, :string
      attribute :body_cell_style, :string
      attribute :footer_cell_style, :string
      attribute :border_stroke_color, :string
      attribute :border_stroke_weight, :float

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'based_on', to: :based_on
        map 'header_cell_style', to: :header_cell_style
        map 'body_cell_style', to: :body_cell_style
        map 'footer_cell_style', to: :footer_cell_style
        map 'border_stroke_color', to: :border_stroke_color
        map 'border_stroke_weight', to: :border_stroke_weight
      end
    end

    # FrameCellStyle frame-model value.
    class FrameCellStyle < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :based_on, :string
      attribute :fill_color, :string
      attribute :vertical_justification, :string
      attribute :insets, Lutaml::Model::Type::Value

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'based_on', to: :based_on
        map 'fill_color', to: :fill_color
        map 'vertical_justification', to: :vertical_justification
        map 'insets', to: :insets
      end
    end

    # FramePageMargins frame-model value.
    class FramePageMargins < Lutaml::Model::Serializable
      attribute :top, :float
      attribute :bottom, :float
      attribute :left, :float
      attribute :right, :float
      attribute :columns, :integer
      attribute :column_gutter, :float

      key_value do
        map 'top', to: :top
        map 'bottom', to: :bottom
        map 'left', to: :left
        map 'right', to: :right
        map 'columns', to: :columns
        map 'column_gutter', to: :column_gutter
      end
    end

    # FramePage frame-model value.
    class FramePage < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :bounds, Lutaml::Model::Type::Value
      attribute :margins, FramePageMargins
      attribute :master_page, :string

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'bounds', to: :bounds
        map 'margins', to: :margins
        map 'master_page', to: :master_page
      end
    end

    # FrameTextWrap frame-model value.
    class FrameTextWrap < Lutaml::Model::Serializable
      attribute :mode, :string
      attribute :side, :string
      attribute :offsets, Lutaml::Model::Type::Value
      attribute :invert, :boolean

      key_value do
        map 'mode', to: :mode
        map 'side', to: :side
        map 'offsets', to: :offsets
        map 'invert', to: :invert
      end
    end

    # FrameGrid frame-model value.
    class FrameGrid < Lutaml::Model::Serializable
      attribute :baseline_start, :float
      attribute :baseline_division, :float
      attribute :baseline_grid_shown, :boolean
      attribute :character_grid_size, :float
      attribute :character_grid_shown, :boolean

      key_value do
        map 'baseline_start', to: :baseline_start
        map 'baseline_division', to: :baseline_division
        map 'baseline_grid_shown', to: :baseline_grid_shown
        map 'character_grid_size', to: :character_grid_size
        map 'character_grid_shown', to: :character_grid_shown
      end
    end

    # FramePageItem frame-model value.
    class FramePageItem < Lutaml::Model::Serializable
      attribute :kind, :string
      attribute :id, :string
      attribute :story_id, :string
      attribute :bounds, Lutaml::Model::Type::Value
      attribute :transform, Lutaml::Model::Type::Value
      attribute :previous_frame, :string
      attribute :next_frame, :string
      attribute :columns, :integer
      attribute :inset, Lutaml::Model::Type::Value
      attribute :vertical_justification, :string
      attribute :first_baseline_offset, :float
      attribute :text_wrap, FrameTextWrap
      attribute :frame_grid, FrameGrid
      attribute :fill_color, :string
      attribute :stroke_color, :string
      attribute :stroke_weight, :float
      attribute :asset_uri, :string
      attribute :alt, :string
      attribute :path, Lutaml::Model::Type::Value
      attribute :start_point, Lutaml::Model::Type::Value
      attribute :end_point, Lutaml::Model::Type::Value
      attribute :layer_id, :string
      attribute :conditions, :string, collection: true
      attribute :children, FramePageItem, collection: true

      key_value do
        map 'kind', to: :kind
        map 'id', to: :id
        map 'story_id', to: :story_id
        map 'bounds', to: :bounds
        map 'transform', to: :transform
        map 'previous_frame', to: :previous_frame
        map 'next_frame', to: :next_frame
        map 'columns', to: :columns
        map 'inset', to: :inset
        map 'vertical_justification', to: :vertical_justification
        map 'first_baseline_offset', to: :first_baseline_offset
        map 'text_wrap', to: :text_wrap
        map 'frame_grid', to: :frame_grid
        map 'fill_color', to: :fill_color
        map 'stroke_color', to: :stroke_color
        map 'stroke_weight', to: :stroke_weight
        map 'asset_uri', to: :asset_uri
        map 'alt', to: :alt
        map 'path', to: :path
        map 'start_point', to: :start_point
        map 'end_point', to: :end_point
        map 'layer_id', to: :layer_id
        map 'conditions', to: :conditions
        map 'children', to: :children
      end
    end

    # FrameParentPageOverride frame-model value.
    class FrameParentPageOverride < Lutaml::Model::Serializable
      attribute :parent_page_id, :string
      attribute :page_id, :string

      key_value do
        map 'parent_page_id', to: :parent_page_id
        map 'page_id', to: :page_id
      end
    end

    # FrameSpreadParentRef frame-model value.
    class FrameSpreadParentRef < Lutaml::Model::Serializable
      attribute :parent_spread_id, :string
      attribute :page_overrides, FrameParentPageOverride, collection: true

      key_value do
        map 'parent_spread_id', to: :parent_spread_id
        map 'page_overrides', to: :page_overrides
      end
    end

    # FrameParentSpread frame-model value.
    class FrameParentSpread < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :pages, FramePage, collection: true
      attribute :items, FramePageItem, collection: true

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'pages', to: :pages
        map 'items', to: :items
      end
    end

    # FrameSpread frame-model value.
    class FrameSpread < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :pages, FramePage, collection: true
      attribute :items, FramePageItem, collection: true
      attribute :parent, FrameSpreadParentRef

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'pages', to: :pages
        map 'items', to: :items
        map 'parent', to: :parent
      end
    end

    # FrameParagraph frame-model value.
    class FrameParagraph < Lutaml::Model::Serializable
      attribute :style_id, :string
      attribute :runs, Lutaml::Model::Type::Value

      key_value do
        map 'style_id', to: :style_id
        map 'runs', to: :runs
      end
    end

    # FrameNote frame-model value.
    class FrameNote < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :kind, :string
      attribute :marker, :string
      attribute :paragraphs, FrameParagraph, collection: true

      key_value do
        map 'id', to: :id
        map 'kind', to: :kind
        map 'marker', to: :marker
        map 'paragraphs', to: :paragraphs
      end
    end

    # FrameTableRow frame-model value.
    class FrameTableRow < Lutaml::Model::Serializable
      attribute :row_type, :string
      attribute :min_height, :float
      attribute :cells, Lutaml::Model::Type::Value, collection: true

      key_value do
        map 'row_type', to: :row_type
        map 'min_height', to: :min_height
        map 'cells', to: :cells
      end
    end

    # FrameTable frame-model value.
    class FrameTable < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :style_id, :string
      attribute :column_widths, :float, collection: true
      attribute :rows, FrameTableRow, collection: true

      key_value do
        map 'id', to: :id
        map 'style_id', to: :style_id
        map 'column_widths', to: :column_widths
        map 'rows', to: :rows
      end
    end

    # FrameAnchoredItem frame-model value.
    class FrameAnchoredItem < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :inline_position, :boolean
      attribute :item, FramePageItem

      key_value do
        map 'id', to: :id
        map 'inline_position', to: :inline_position
        map 'item', to: :item
      end
    end

    # FrameStory frame-model value.
    class FrameStory < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :paragraphs, FrameParagraph, collection: true
      attribute :notes, FrameNote, collection: true
      attribute :tables, FrameTable, collection: true
      attribute :anchored_items, FrameAnchoredItem, collection: true

      key_value do
        map 'id', to: :id
        map 'paragraphs', to: :paragraphs
        map 'notes', to: :notes
        map 'tables', to: :tables
        map 'anchored_items', to: :anchored_items
      end
    end

    # FrameSection frame-model value.
    class FrameSection < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :page_start, :string
      attribute :page_ids, :string, collection: true
      attribute :page_number_start, :integer
      attribute :page_number_style, :string
      attribute :marker, :string
      attribute :continue_numbering, :boolean

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'page_start', to: :page_start
        map 'page_ids', to: :page_ids
        map 'page_number_start', to: :page_number_start
        map 'page_number_style', to: :page_number_style
        map 'marker', to: :marker
        map 'continue_numbering', to: :continue_numbering
      end
    end

    # FrameVariable frame-model value.
    class FrameVariable < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :kind, :string
      attribute :value, :string

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'kind', to: :kind
        map 'value', to: :value
      end
    end

    # FrameCrossReference frame-model value.
    class FrameCrossReference < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :name, :string
      attribute :source, :string
      attribute :target, :string
      attribute :format, :string

      key_value do
        map 'id', to: :id
        map 'name', to: :name
        map 'source', to: :source
        map 'target', to: :target
        map 'format', to: :format
      end
    end

    # FrameStructureRole frame-model value.
    class FrameStructureRole < Lutaml::Model::Serializable
      attribute :id, :string
      attribute :role, :string
      attribute :target, :string
      attribute :alt, :string

      key_value do
        map 'id', to: :id
        map 'role', to: :role
        map 'target', to: :target
        map 'alt', to: :alt
      end
    end

    # FrameDocument frame-model value.
    class FrameDocument < Lutaml::Model::Serializable
      attribute :schema, :string
      attribute :schema_version, :string
      attribute :metadata, FrameMetadata
      attribute :preferences, FramePreferences
      attribute :layers, FrameLayer, collection: true
      attribute :conditions, FrameCondition, collection: true
      attribute :swatches, FrameSwatch, collection: true
      attribute :gradients, FrameGradient, collection: true
      attribute :paragraph_styles, FrameParagraphStyle, collection: true
      attribute :character_styles, FrameCharacterStyle, collection: true
      attribute :object_styles, FrameObjectStyle, collection: true
      attribute :table_styles, FrameTableStyle, collection: true
      attribute :cell_styles, FrameCellStyle, collection: true
      attribute :parent_spreads, FrameParentSpread, collection: true
      attribute :spreads, FrameSpread, collection: true
      attribute :stories, FrameStory, collection: true
      attribute :sections, FrameSection, collection: true
      attribute :variables, FrameVariable, collection: true
      attribute :cross_references, FrameCrossReference, collection: true
      attribute :structure_roles, FrameStructureRole, collection: true

      key_value do
        map 'schema', to: :schema
        map 'schema_version', to: :schema_version
        map 'metadata', to: :metadata
        map 'preferences', to: :preferences
        map 'layers', to: :layers
        map 'conditions', to: :conditions
        map 'swatches', to: :swatches
        map 'gradients', to: :gradients
        map 'paragraph_styles', to: :paragraph_styles
        map 'character_styles', to: :character_styles
        map 'object_styles', to: :object_styles
        map 'table_styles', to: :table_styles
        map 'cell_styles', to: :cell_styles
        map 'parent_spreads', to: :parent_spreads
        map 'spreads', to: :spreads
        map 'stories', to: :stories
        map 'sections', to: :sections
        map 'variables', to: :variables
        map 'cross_references', to: :cross_references
        map 'structure_roles', to: :structure_roles
      end
    end
  end
end
