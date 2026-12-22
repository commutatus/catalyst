module Catalyst
  # Stream names are signed for one user, and that user's access is checked again on every subscription.
  module UserBoundStream
    extend ActiveSupport::Concern

    TOKEN_LIFETIME = 12.hours

    class_methods do
      def verifier
        Rails.application.message_verifier(name.underscore)
      end

      private

      def sign_stream(user_id, **data)
        verifier.generate({user_id:, **data}, expires_in: TOKEN_LIFETIME)
      end
    end

    private

    def stream_data
      data = self.class.verifier.verified(params[:stream])
      return unless data.is_a?(Hash)

      data = data.symbolize_keys
      data if allowed_user?(data[:user_id])
    end

    def allowed_user?(user_id)
      user = Catalyst.config.user_class.find_by(id: user_id)
      return false unless user&.ct_role&.catalyst_ai_enabled?

      # Host apps that don't identify their cable connections rely on the signed token alone.
      connected_user = connection.try(:current_user)
      connected_user.nil? || connected_user == user
    end
  end
end
