module CmAdmin
  module UI
    module Badge
      class Component < CmAdmin::ApplicationComponent
        COLORS = %i[gray blue yellow orange purple cyan green red].freeze

        # badge_class lets host apps keep passing their own classes from the `badge_class:` column option;
        # color covers the built-in palette.
        def initialize(label:, color: :gray, badge_class: nil, helper_text: nil)
          @label = label
          @color = validate_inclusion!(:color, color, COLORS)
          @badge_class = badge_class.presence
          @helper_text = helper_text
        end

        def tag_class
          @badge_class || "cm-badge-#{@color}"
        end
      end
    end
  end
end
