module Catalyst
  module UI
    module EmptyState
      class Component < Catalyst::ApplicationComponent
        renders_one :actions

        def initialize(title:, description: nil, icon: "fa-regular fa-folder-open", **html_attrs)
          @title = title
          @description = description
          @icon = icon
          @html_attrs = html_attrs
        end

        def container_attributes
          @html_attrs.merge(class: class_names("empty-state-container", @html_attrs[:class]))
        end
      end
    end
  end
end
