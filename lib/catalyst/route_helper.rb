module Catalyst
  # Builds the per-model `ct_<action>_<model>_path` route helpers.
  #
  #   ct_path(:show, @model, ar_object)          # ct_show_blog_path(ar_object)
  #   ct_path(:index, Blog, view_type: "kanban") # ct_index_blog_path(view_type: "kanban")
  #
  # `model` can be a Catalyst::Model, an ActiveRecord class or record, or a
  # route segment (string/symbol). Included where the `catalyst` route proxy is
  # available, so the request's script name is kept; elsewhere, call
  # `Catalyst::RouteHelper.ct_path`, which uses the engine's url helpers.
  module RouteHelper
    extend self

    def ct_path(action, model, *args, **opts)
      if Catalyst::Extensions.extension_action_name?(action)
        extension_path = Catalyst::Extensions.path_for(action, model, *args.first(1), **opts)
        return extension_path if extension_path.present?
      end

      routes = respond_to?(:catalyst, true) ? catalyst : Catalyst::Engine.routes.url_helpers
      routes.public_send(:"ct_#{action}_#{RouteHelper.route_model_name(model)}_path", *args, **opts)
    end

    def self.route_model_name(model)
      name = case model
      when String, Symbol then model.to_s
      when Class, Catalyst::Model then model.name
      else model.class.name
      end
      Catalyst::Model.singular_route_key_for(name)
    end
  end
end
