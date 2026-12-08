module Catalyst
  module UI
    module Modal
      class Component < Catalyst::ApplicationComponent
        SIZES = %i[sm md lg xl fullscreen].freeze

        renders_one :header
        renders_one :body
        renders_one :footer

        def initialize(id:, title: nil, size: :md, scrollable: false, title_attrs: {}, **html_attrs)
          @id = id
          @title = title
          @size = validate_inclusion!(:size, size, SIZES)
          @scrollable = scrollable
          @title_attrs = title_attrs
          @html_attrs = html_attrs
        end

        def title_id
          "#{@id}-label"
        end

        def title_attributes
          @title_attrs.merge(id: title_id, class: class_names("dialog-title", @title_attrs[:class]))
        end

        def render_header?
          header? || @title.present?
        end

        def dialog_attributes
          size_class = "dialog-#{@size}" unless @size == :md
          attrs = @html_attrs.merge(
            id: @id,
            class: class_names("dialog", size_class, @html_attrs[:class], "dialog-scrollable": @scrollable)
          )
          attrs["aria-labelledby"] = title_id if @title.present?
          attrs
        end
      end
    end
  end
end
