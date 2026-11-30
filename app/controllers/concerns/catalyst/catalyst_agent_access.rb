module Catalyst
  module CatalystAgentAccess
    extend ActiveSupport::Concern

    included do
      before_action :ensure_catalyst_agent_enabled
    end

    private

    def ensure_catalyst_agent_enabled
      head :not_found unless ::Current.user&.ct_role&.catalyst_ai_enabled?
    end
  end
end
