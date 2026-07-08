module CmAdmin
  module ViewHelpers
    module SharedHelper
      def select_options_for_timezones(_ = nil, _ = nil)
        ActiveSupport::TimeZone.all.map(&:tzinfo).map do |tz|
          [tz.identifier, tz.identifier]
        end.uniq.sort
      end
    end
  end
end
