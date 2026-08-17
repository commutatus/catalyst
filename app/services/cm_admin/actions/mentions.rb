module CmAdmin
  module Actions
    class Mentions < Base
      Result = Struct.new(:ar_object, :applied_filter_params, keyword_init: true)

      def call
        authorize_resource
        records = policy_scope
        records = records.includes(action.eager_load_associations) if action.eager_load_associations.present?
        records = controller.send(:apply_scopes, records)
        search_query = params.delete(:filter)
        params[:filters] = { search: search_query } if search_query.present?
        index_action = CmAdmin::Models::Action.find_by(model, name: 'index')
        applied_filter_params = model.filter_params(params, action: index_action)

        Result.new(
          ar_object: controller.send(:filter_by, params, records, filter_params: applied_filter_params,
                                                                  filter_definition_list: index_action&.filters),
          applied_filter_params:
        )
      end

      private

      def policy_scope
        "CmAdmin::#{model.name}PolicyMentionScope".constantize.new(Current.user, model.name.constantize).resolve
      end

      def authorize_resource
        policy_class = "CmAdmin::#{controller.controller_name.classify}Policy".safe_constantize
        return unless policy_class

        controller.send(:authorize, controller.instance_variable_get(:@ar_object), policy_class:)
      end
    end
  end
end
