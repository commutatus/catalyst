module Catalyst
  module Auth
    class ValidatePasswordResetToken
      EXPIRATION = 30.minutes

      def self.call(token:, resource_class:)
        new(token:, resource_class:).call
      end

      def initialize(token:, resource_class:)
        @token = token
        @resource_class = resource_class
      end

      def call
        return result(:invalid) if token.blank?

        user = resource_class.find_by(reset_password_token: token)
        return result(:invalid) if user.blank?
        return result(:expired) unless user.reset_password_sent_at.present? && user.reset_password_sent_at > EXPIRATION.ago

        result(:valid, user:)
      end

      private

      attr_reader :token, :resource_class

      def result(reason, user: nil)
        {success: reason == :valid, reason:, user:, errors: []}
      end
    end
  end
end
