module CmAdmin
  module Actions
    class Mentions < Base
      def call
        authorize_resource
        records = policy_scope
        records = records.lazy_preload(*action.eager_load_associations) if action.eager_load_associations.present?
        records = apply_scopes(records)
        search_query = params.delete(:filter)
        params[:filters] = {search: search_query} if search_query.present?
        index_action = CmAdmin::Models::Action.find_by(model, name: "index")
        applied_filter_params = model.filter_params(params, action: index_action)
        assign_instance_variable(:@applied_filter_params, applied_filter_params)
        assign_instance_variable(:@ar_object, filter_by(params, records, filter_params: applied_filter_params, filter_definition_list: index_action&.filters))

        respond(html: {partial: "cm_admin/main/mentions_list", collection: ar_object.data, as: :mention_model_record})
      end

      private

      def policy_scope
        "CmAdmin::#{model.name}PolicyMentionScope".constantize.new(Current.user, model.name.constantize).resolve
      end

      def authorize_resource
        policy_class = "CmAdmin::#{controller.controller_name.classify}Policy".safe_constantize
        return unless policy_class

        controller.send(:authorize, ar_object, policy_class:)
      end
    end
  end
end
