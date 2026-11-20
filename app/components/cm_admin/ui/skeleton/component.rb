module CmAdmin
  module UI
    # Placeholder lines shown while a dashboard widget (or a show-page section
    # widget) loads its content inside a lazy turbo frame.
    module Skeleton
      class Component < CmAdmin::ApplicationComponent
        def initialize(**html_attrs)
          @html_attrs = html_attrs
        end

        def skeleton_attributes
          @html_attrs.merge(class: class_names("cm-dashboard-skeleton", @html_attrs[:class]), role: "status")
        end
      end
    end
  end
end
