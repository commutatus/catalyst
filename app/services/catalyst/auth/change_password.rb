module Catalyst
  module Auth
    class ChangePassword
      INCORRECT_CURRENT_MESSAGE = "The current password you entered is incorrect. Please try again."
      SUCCESS_MESSAGE = "Password updated successfully."

      def self.call(user:, current_password:, password:, password_confirmation:)
        new(user:, current_password:, password:, password_confirmation:).call
      end

      def initialize(user:, current_password:, password:, password_confirmation:)
        @user = user
        @current_password = current_password
        @password = password
        @password_confirmation = password_confirmation
      end

      def call
        return failure(INCORRECT_CURRENT_MESSAGE) unless user.valid_password?(current_password)

        if user.update(password:, password_confirmation:)
          {success: true, user:, message: SUCCESS_MESSAGE, errors: []}
        else
          failure(user.errors.full_messages.join("<br>"))
        end
      end

      private

      attr_reader :user, :current_password, :password, :password_confirmation

      def failure(message)
        {success: false, user:, message:, errors: [message]}
      end
    end
  end
end
