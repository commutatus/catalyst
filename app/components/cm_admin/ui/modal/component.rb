module CmAdmin
  module UI
    module Modal
      class Component < CmAdmin::ApplicationComponent
        SIZES = %i[sm md lg xl].freeze

        renders_one :body
        renders_one :footer

        def initialize(id:, title:, size: :md, scrollable: false, dialog_attrs: {}, **html_attrs)
          @id = id
          @title = title
          @size = validate_inclusion!(:size, size, SIZES)
          @scrollable = scrollable
          @dialog_attrs = dialog_attrs.to_h.symbolize_keys
          @html_attrs = html_attrs
        end

        def title_id
          "#{@id}-label"
        end

        def modal_attributes
          @html_attrs.merge(
            id: @id,
            class: class_names("modal", "fade", @html_attrs[:class]),
            tabindex: "-1",
            "aria-hidden": "true",
            "aria-labelledby": title_id
          )
        end

        def dialog_attributes
          size_class = "modal-#{@size}" unless @size == :md
          @dialog_attrs.merge(
            class: class_names("modal-dialog", size_class, @dialog_attrs[:class], "modal-dialog-scrollable": @scrollable)
          )
        end
      end
    end
  end
end
