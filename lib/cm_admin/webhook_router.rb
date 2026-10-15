module CmAdmin
  # Rack endpoint backing the generic webhook routes:
  #   POST /webhooks/:service
  #   POST /webhooks/:service/:event_id
  #
  # Resolves :service to a CmAdmin::*WebhooksController subclass by
  # convention (e.g. service=postmark -> CmAdmin::PostmarkWebhooksController,
  # service=bright_data -> CmAdmin::BrightDataWebhooksController) and
  # dispatches to its receive action. Responds 404 when no matching
  # WebhooksController subclass exists.
  module WebhookRouter
    module_function

    def call(env)
      path_parameters = env['action_dispatch.request.path_parameters'] ||= {}
      controller_class = "CmAdmin::#{path_parameters[:service].to_s.camelize}WebhooksController".safe_constantize

      unless controller_class.is_a?(Class) && controller_class <= WebhooksController
        return [404, { 'content-type' => 'text/plain' }, ['Not Found']]
      end

      path_parameters[:controller] = controller_class.controller_path
      path_parameters[:action] = 'receive'
      controller_class.action(:receive).call(env)
    end
  end
end
