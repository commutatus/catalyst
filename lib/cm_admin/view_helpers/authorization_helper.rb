module CmAdmin
  module ViewHelpers
    module AuthorizationHelper
      def has_valid_policy(ar_object, action_name)
        if ar_object.instance_of?(OpenStruct) && ar_object&.parent_record.present? && ar_object&.associated_model.present?
          policy_object = ar_object.parent_record
          associated_model = ar_object.associated_model

          policy_instance = "CmAdmin::#{associated_model}Policy".constantize.new(:cm_admin, policy_object)

          return true unless policy_instance.methods.include?(:"#{action_name}?")

          policy_instance.send(:"#{action_name}?")
        else
          policy_object = ar_object.instance_of?(OpenStruct) ? @model.name.classify.constantize : ar_object
          policy_action_name = :"#{action_name}?"

          return false if policy([:cm_admin, policy_object]).methods.exclude?(policy_action_name)

          policy([:cm_admin, policy_object]).send(policy_action_name)
        end
      end

      def display_action?(action:, record: nil, model: nil)
        model_name = model&.name.presence || @associated_model&.name.presence || @model.name
        return false if action.blank? || action.action_type.to_s == 'tab_scoped'

        policy_action_name = :"#{action.name}?"
        policy_object = policy([:cm_admin, model_name.classify.constantize])
        current_record = record.presence || @ar_object # @ar_object is used for index/show/collection actions

        unless action.name.present? && policy_object.respond_to?(policy_action_name) &&
               policy_object.send(policy_action_name)
          return false
        end

        policy_scope_class = "CmAdmin::#{model_name}Policy#{action.name.classify}Scope".constantize
        scoped_model = policy_scope_class.new(Current.user, model_name.constantize).resolve.select(:id)

        record_exists = if action.route_type.to_s == 'collection'
                          scoped_model.exists?
                        else
                          scoped_model.where(id: current_record.id).exists?
                        end

        record_exists && action.display_if.call(current_record)
      end
    end
  end
end
