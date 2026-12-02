module Catalyst
  module Customisation::WebhookEvent
    extend ActiveSupport::Concern

    # Override in host app to add application-specific webhook processing.
    def perform_host_processing
    end
  end
end
