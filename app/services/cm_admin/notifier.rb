module CmAdmin
  # Backs CmAdmin.notify: stores one CmNotification per recipient, which they see on their next page load.
  # With realtime: true it is also pushed to the browsers that have the admin open.
  class Notifier
    class << self
      def call(audience, title:, type: :info, realtime: false, **attributes)
        recipients_for(audience).map do |recipient|
          ::CmNotification.create!(recipient:, title:, level: type, **attributes).tap do |notification|
            notification.deliver if realtime
          end
        end
      end

      # False until the host app has run the cm_admin:add_notifications migration.
      def available?
        ::CmNotification.table_exists?
      end

      # Turns the audience given to CmAdmin.notify into the records to store as CmNotification#recipient.
      # A nil recipient means everyone; a user or a CmRole each have their own stream.
      def recipients_for(audience)
        case audience
        when :everyone, nil then [nil]
        when Array, ActiveRecord::Relation then audience
        else [audience]
        end
      end
    end
  end
end
