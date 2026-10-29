module CmAdmin
  module CatalystAiAccess
    extend ActiveSupport::Concern

    included do
      before_action :ensure_catalyst_ai_enabled
    end

    private

    def ensure_catalyst_ai_enabled
      head :not_found unless Current.user&.cm_role&.catalyst_ai_enabled?
    end
  end
end
