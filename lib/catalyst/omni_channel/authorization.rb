module Catalyst
  module OmniChannel
    module Authorization
      module_function

      # Single gate for inbox access — the controller and the sidebar policy
      # both resolve through here so the permission rule can't drift. Fail-open
      # when no permission model is configured and Catalyst::Conversation is not
      # registered as a cm-admin model.
      def allowed?(action)
        model_name = Catalyst.config.omni_channel.effective_permission_model
        return true if model_name.blank?

        Catalyst::Authorization.allowed?(model_name, model_name.safe_constantize, action)
      end
    end
  end
end
