module CmAdmin
  class NotificationChannel < ActionCable::Channel::Base
    EVERYONE_BROADCASTING = "cm_admin:notifications:everyone".freeze

    class << self
      def broadcast_notification(notification)
        html = ActionController::Base.render(CmAdmin::UI::Toast::Component.from_notification(notification), layout: false)
        ActionCable.server.broadcast(broadcasting_for(notification.recipient), {id: notification.id, html:})
      end

      def broadcasting_for(recipient)
        return EVERYONE_BROADCASTING unless recipient

        "cm_admin:notifications:#{recipient.class.base_class.name.underscore}:#{recipient.id}"
      end

      def broadcastings_for_user(user)
        [EVERYONE_BROADCASTING, broadcasting_for(user), user.try(:cm_role)&.then { |role| broadcasting_for(role) }].compact
      end

      def signed_stream(user)
        verifier.generate(user.id, expires_in: 24.hours)
      end

      def verifier
        Rails.application.message_verifier("cm_admin/notification_channel")
      end
    end

    def subscribed
      user_id = self.class.verifier.verified(params[:stream])
      user = CmAdmin.config.user_class.find_by(id: user_id) if user_id
      return reject unless user

      self.class.broadcastings_for_user(user).each { |broadcasting| stream_from(broadcasting) }
    end
  end
end
