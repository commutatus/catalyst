module Catalyst
  module Models
    class MobileTab
      DEFAULT_ICONS = {ios: "square.grid.2x2", android: "apps"}.freeze

      attr_reader :title, :position

      def initialize(title: nil, position: nil, ios_icon: nil, android_icon: nil)
        @title = title
        @position = position
        @icons = {ios: ios_icon, android: android_icon}
      end

      def icon(platform)
        @icons[platform.to_sym].presence || DEFAULT_ICONS.fetch(platform.to_sym)
      end
    end
  end
end
