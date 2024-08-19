module CmAdmin
  module Models
    class Alert
      attr_accessor :alerts, :display_if

      def initialize(alerts, display_if = nil)
        @alerts = alerts
        self.display_if = display_if || ->(arg) { true }
      end
    end
  end
end
