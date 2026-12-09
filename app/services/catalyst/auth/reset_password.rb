module Catalyst
  module Auth
    class ResetPassword
      REQUIRED_MESSAGE = "Password and Confirm Password are required"

      def self.call(user:, password:, password_confirmation:)
        new(user:, password:, password_confirmation:).call
      end

      def initialize(user:, password:, password_confirmation:)
        @user = user
        @password = password
        @password_confirmation = password_confirmation
      end

      def call
        return failure([REQUIRED_MESSAGE]) if password.blank? || password_confirmation.blank?

        if user.update(password:, password_confirmation:, reset_password_token: nil)
          {success: true, user:, errors: []}
        else
          failure(user.errors.full_messages)
        end
      end

      private

      attr_reader :user, :password, :password_confirmation

      def failure(errors)
        {success: false, user:, errors:}
      end
    end
  end
end
