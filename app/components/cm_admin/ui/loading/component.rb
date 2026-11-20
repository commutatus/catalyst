module CmAdmin
  module UI
    module Loading
      class Component < CmAdmin::ApplicationComponent
        def initialize(text: nil, **html_attrs)
          @text = text
          @html_attrs = html_attrs
        end

        def loading_attributes
          @html_attrs.merge(class: class_names("cm-loading", @html_attrs[:class]), role: "status")
        end
      end
    end
  end
end
