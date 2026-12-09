module Catalyst
  module UI
    # Placeholder lines shown while a dashboard widget (or a show-page section
    # widget) loads its content inside a lazy turbo frame.
    module Skeleton
      class Component < Catalyst::ApplicationComponent
        def initialize(**html_attrs)
          @html_attrs = html_attrs
        end

        def skeleton_attributes
          @html_attrs.merge(class: class_names("ct-dashboard-skeleton", @html_attrs[:class]), role: "status")
        end
      end
    end
  end
end
