module CmAdmin
  module ViewHelpers
    module SharedHelper
      def associated_record_from_params
        associated_class = params["associated_class"]
        associated_id = params["associated_id"]
        return unless associated_class.is_a?(String) && associated_id.is_a?(String)

        CmAdmin::Model.find_by(name: associated_class.classify)&.ar_model&.find_by(id: associated_id)
      end

      def select_options_for_timezones(_ = nil, _ = nil)
        ActiveSupport::TimeZone.all.map(&:tzinfo).map do |tz|
          [tz.identifier, tz.identifier]
        end.uniq.sort
      end
    end
  end
end
