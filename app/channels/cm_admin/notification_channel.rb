module CmAdmin
  class NotificationChannel < ActionCable::Channel::Base
    EVERYONE_BROADCASTING = "cm_admin:notifications:everyone".freeze

    class << self
      def broadcast_notification(notification)
        ActionCable.server.broadcast(broadcasting_for(notification.recipient), payload_for(notification))
      end

      def payload_for(notification)
        component_class = notification.banner? ? CmAdmin::UI::Alert::Component : CmAdmin::UI::Toast::Component
        html = ActionController::Base.render(component_class.from_notification(notification), layout: false)
        {id: notification.id, display: notification.display, html:}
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
      @user = CmAdmin.config.user_class.find_by(id: user_id) if user_id
      return reject unless @user

      self.class.broadcastings_for_user(@user).each { |broadcasting| stream_from(broadcasting) }
      transmit_pending
    end

    # Called by the browser after each page load, to pick up notifications sent without realtime: true.
    def pending
      transmit_pending
    end

    # Called by the browser once it has shown a notification, so it is not shown again on the next page.
    def seen(data)
      ::CmNotification.find_by(id: data["id"])&.seen_by(@user)
    end

    private

    def transmit_pending
      ::CmNotification.pending_for(@user).each { |notification| transmit(self.class.payload_for(notification)) }
    end
  end
end
