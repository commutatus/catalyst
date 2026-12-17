module Catalyst
  module UI
    module Badge
      class Component < Catalyst::ApplicationComponent
        COLORS = %i[gray blue yellow orange purple cyan green red].freeze

        def initialize(label:, color: :gray, badge_class: nil, helper_text: nil)
          @label = label
          @color = validate_inclusion!(:color, color, COLORS)
          @badge_class = badge_class.presence
          @helper_text = helper_text
        end

        def badge_class
          @badge_class || "ct-badge-#{@color}"
        end
      end
    end
  end
end
