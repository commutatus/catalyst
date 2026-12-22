module Catalyst
  module Auth
    class RequestPasswordReset
      def self.call(identifier:)
        new(identifier:).call
      end

      def initialize(identifier:)
        @identifier = identifier
      end

      def call
        user = Catalyst.config.user_lookup.call(identifier)
        return result(:not_found) unless user.present? && user.can_access_admin_panel?
        return result(:throttled) if user.reset_password_sent_at.present? && user.reset_password_sent_at > 5.minutes.ago

        user.update_columns(reset_password_sent_at: Time.current, reset_password_token: Devise.friendly_token(20))
        result(:issued, user:)
      end

      private

      attr_reader :identifier

      def result(reason, user: nil)
        {success: reason == :issued, reason:, user:, errors: []}
      end
    end
  end
end
