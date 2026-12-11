module Catalyst
  module Actions
    class Mentions < Base
      def call
        authorize_resource
        search_query = params.delete(:filter)
        params[:filters] = {search: search_query} if search_query.present?
        index_action = Catalyst::Models::Action.find_by(model, name: "index")
        applied_filter_params = model.filter_params(params, action: index_action)
        assign_instance_variable(:@applied_filter_params, applied_filter_params)
        assign_instance_variable(:@ar_object, filter_by(params, policy_scope, filter_params: applied_filter_params, view: mentions_view(index_action)))

        respond(html: {partial: "catalyst/main/mentions_list", collection: ar_object.data, as: :mention_model_record})
      end

      private

      def policy_scope
        Catalyst::Authorization.policy_scope(model.name, :mentions)
      end

      # The mentions action's own scopes and eager loads, searched with the index filters.
      def mentions_view(index_action)
        Catalyst::Models::Views::Base.new(action:).tap do |view|
          view.owner = model
          view.scopes = action.scopes
          view.eager_load_associations = action.eager_load_associations
          view.filters = index_action&.filters || []
        end
      end
    end
  end
end
