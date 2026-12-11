module Catalyst
  # One table column, normalized from whatever the page declares it with:
  # Catalyst::Models::Column (index), Catalyst::Models::Field (show),
  # Catalyst::Models::FormField (forms) or the plain hashes dashboard widgets use.
  # Catalyst::UI::Table and the components built on it only deal with this class.
  #
  # name:       attribute read from each row
  # label:      header text or I18n key; blank renders an empty header
  # field_type: emitted as data-field-type, which the table styles key on
  # source:     the object the column was built from, handed back to link lambdas
  # renderable: object handed to the field helpers (show_field_value, copy button)
  # hidden:     kept in the DOM with d-none (manage-columns feature, non-viewable dashboard columns)
  # no_wrap:    skips the text-ellipsis truncation on the cell
  # html_attrs: attributes set on both the th and the td
  class TableColumn
    HASH_RENDERABLE_ATTRIBUTES = %i[field_type badge_class badge_helper_texts format prefix suffix precision link_text].freeze

    attr_reader :name, :label, :source, :renderable, :css_class, :html_attrs

    # Builds a TableColumn from any supported source. `overrides` replace the
    # attributes derived from the source (for example `hidden: true`).
    def self.wrap(source, **overrides)
      case source
      when TableColumn then source.with(**overrides)
      when Hash then from_hash(source, **overrides)
      when Catalyst::Models::FormField then from_form_field(source, **overrides)
      else from_model(source, **overrides)
      end
    end

    # Catalyst::Models::Column and Catalyst::Models::Field.
    def self.from_model(column, **overrides)
      new(
        name: column.field_name,
        label: column.try(:header).presence || column.try(:label).presence || column.field_name.to_s.humanize,
        field_type: column.field_type,
        source: column,
        renderable: column,
        no_wrap: column.try(:no_wrap),
        css_class: column.try(:ct_css_class),
        display_if: column.display_if,
        **overrides
      )
    end

    # Catalyst::Models::FormField: the cells hold inputs, so there is no renderable.
    def self.from_form_field(field, **overrides)
      new(
        name: field.field_name,
        label: field.label,
        field_type: field.input_type,
        source: field,
        html_attrs: field.header_html_attrs || {},
        display_if: nil,
        **overrides
      )
    end

    # Dashboard-style hashes, wrapped in a real Column so the field helpers work.
    def self.from_hash(hash, **overrides)
      name = hash[:field_name] || hash[:field]
      new(
        name:,
        label: hash[:header].presence || hash[:label].presence || name.to_s.humanize,
        field_type: hash[:field_type],
        source: hash,
        renderable: Catalyst::Models::Column.new(name, hash.slice(*HASH_RENDERABLE_ATTRIBUTES)),
        hidden: hash[:hidden],
        no_wrap: hash[:no_wrap],
        css_class: hash[:ct_css_class],
        html_attrs: hash[:html_attrs],
        display_if: hash[:display_if],
        **overrides
      )
    end

    def initialize(name:, label: nil, field_type: nil, source: nil, renderable: nil, hidden: false,
      no_wrap: false, css_class: nil, html_attrs: {}, display_if: nil)
      @name = name
      @label = label
      @field_type = field_type
      @source = source
      @renderable = renderable
      @hidden = hidden
      @no_wrap = no_wrap
      @css_class = css_class
      @html_attrs = (html_attrs || {}).to_h
      @display_if = display_if
    end

    def field_type
      (@field_type || :string).to_s
    end

    # Returns a copy with the given attributes replaced, so .wrap can apply
    # overrides to a column that is already a TableColumn.
    def with(**overrides)
      return self if overrides.empty?

      self.class.new(
        name:,
        label:,
        field_type: @field_type,
        source:,
        renderable:,
        hidden: hidden?,
        no_wrap: @no_wrap,
        css_class:,
        html_attrs:,
        display_if: @display_if,
        **overrides
      )
    end

    # Plain data for a signed payload (table_select's remote rows); rebuilt with
    # .from_hash. Procs (display_if, a lambda link_text) can't be signed and are dropped,
    # so callers must filter display_if columns with visible_to? before signing.
    def to_h
      renderable_attrs = HASH_RENDERABLE_ATTRIBUTES.index_with { |key| renderable.try(key) }
      {field: name, header: label, hidden: hidden?, no_wrap: @no_wrap, ct_css_class: @css_class, html_attrs: @html_attrs}
        .merge(renderable_attrs, field_type: @field_type)
        .reject { |_key, value| value.nil? || value.is_a?(Proc) || value == {} }
    end

    def hidden?
      @hidden.present?
    end

    def truncate?
      @no_wrap.blank?
    end

    # `viewer` is whoever the page is rendered for (Current.user on catalyst pages).
    # `display_if` controls true visibility; the `hidden` flag keeps a column in
    # the DOM with d-none (manage-columns on the index page, non-viewable columns
    # on dashboard widgets).
    def visible_to?(viewer)
      @display_if.nil? || @display_if.call(viewer)
    end

    def header_text
      return "" if label.blank?

      I18n.t(label, default: label.to_s)
    end

    def header_attrs
      attrs_with_visibility(html_attrs.merge(:scope => "col", "data-field-type" => field_type).merge(ct_field_attrs))
    end

    # data-label is the field label the Hotwire Native card layout shows beside each value.
    def cell_attrs
      attrs_with_visibility(html_attrs.merge(ct_field_attrs, "data-label" => header_text))
    end

    private

    def ct_field_attrs
      {"data-ct-field-name" => name.to_s, "data-ct-field-type" => field_type}
    end

    def attrs_with_visibility(attrs)
      return attrs unless hidden?

      attrs.merge(class: [attrs[:class], "d-none"].compact.join(" "))
    end
  end
end
