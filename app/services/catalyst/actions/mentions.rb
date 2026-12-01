module Catalyst
  module Actions
    class Mentions < Base
      def call
        authorize_resource
        records = policy_scope
        records = records.lazy_preload(*action.eager_load_associations) if action.eager_load_associations.present?
        records = apply_scopes(records)
        search_query = params.delete(:filter)
        params[:filters] = {search: search_query} if search_query.present?
        index_action = Catalyst::Models::Action.find_by(model, name: "index")
        applied_filter_params = model.filter_params(params, action: index_action)
        assign_instance_variable(:@applied_filter_params, applied_filter_params)
        assign_instance_variable(:@ar_object, filter_by(params, records, filter_params: applied_filter_params, filter_definition_list: index_action&.filters))

        respond(html: {partial: "catalyst/main/mentions_list", collection: ar_object.data, as: :mention_model_record})
      end

      private

      def policy_scope
        Catalyst::Authorization.policy_scope(model.name, :mentions)
      end
    end
  end
end
