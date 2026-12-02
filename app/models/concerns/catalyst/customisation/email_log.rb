module Catalyst
  module Customisation::EmailLog
    extend ActiveSupport::Concern

    # Override in host app to react when a recipient's delivery status transitions (e.g. hard_bounce).
    def after_recipient_status_update(email:, new_status:)
    end
  end
end
