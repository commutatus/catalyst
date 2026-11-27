module Catalyst
  module UI
    module Loading
      class Component < Catalyst::ApplicationComponent
        def initialize(text: nil, **html_attrs)
          @text = text
          @html_attrs = html_attrs
        end

        def loading_attributes
          @html_attrs.merge(class: class_names("ct-loading", @html_attrs[:class]), role: "status")
        end
      end
    end
  end
end
