module CmAdmin
  module UI
    module Modal
      # Bootstrap 6 replaced Modal with Dialog, built on the native <dialog> element.
      class Component < CmAdmin::ApplicationComponent
        SIZES = %i[sm md lg xl fullscreen].freeze

        renders_one :body
        renders_one :footer

        def initialize(id:, title:, size: :md, scrollable: false, **html_attrs)
          @id = id
          @title = title
          @size = validate_inclusion!(:size, size, SIZES)
          @scrollable = scrollable
          @html_attrs = html_attrs
        end

        def title_id
          "#{@id}-label"
        end

        def dialog_attributes
          size_class = "dialog-#{@size}" unless @size == :md
          @html_attrs.merge(
            id: @id,
            class: class_names("dialog", size_class, @html_attrs[:class], "dialog-scrollable": @scrollable),
            "aria-labelledby": title_id
          )
        end
      end
    end
  end
end
