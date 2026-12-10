module Catalyst
  module UI
    module Drawer
      class Component < Catalyst::ApplicationComponent
        PLACEMENTS = %i[start end].freeze

        def initialize(id:, title: nil, placement: :end, body_attrs: {}, **html_attrs)
          @id = id
          @title = title
          @placement = validate_inclusion!(:placement, placement, PLACEMENTS)
          @body_attrs = body_attrs
          @html_attrs = html_attrs
        end

        def title_id
          "#{@id}-title"
        end

        def body_attributes
          @body_attrs.merge(class: class_names("drawer-body", @body_attrs[:class]))
        end

        def drawer_attributes
          @html_attrs.merge(
            id: @id,
            class: class_names("drawer", "drawer-#{@placement}", "ct-drawer", @html_attrs[:class]),
            "aria-labelledby": title_id
          )
        end
      end
    end
  end
end
