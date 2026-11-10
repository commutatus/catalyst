module CmAdmin
  module ViewHelpers
    module AuthorizationHelper
      def has_valid_policy(ar_object, action_name)
        if ar_object.instance_of?(OpenStruct) && ar_object&.parent_record.present? && ar_object&.associated_model.present?
          policy_instance = CmAdmin::Authorization.policy(ar_object.associated_model, ar_object.parent_record)

          return true unless policy_instance.methods.include?(:"#{action_name}?")

          policy_instance.send(:"#{action_name}?")
        else
          model_name = ar_object.instance_of?(OpenStruct) ? @model.name : ar_object.class.name
          record = ar_object.instance_of?(OpenStruct) ? model_name.constantize : ar_object

          CmAdmin::Authorization.allowed?(model_name, record, action_name)
        end
      end

      def display_action?(action:, record: nil, model: nil)
        model_name = model&.name.presence || @associated_model&.name.presence || @model.name
        return false if action.blank? || action.action_type.to_s == "tab_scoped"

        current_record = record.presence || @ar_object # @ar_object is used for index/show/collection actions

        unless action.name.present? && CmAdmin::Authorization.allowed?(model_name, model_name.constantize, action.name)
          return false
        end

        scoped_model = CmAdmin::Authorization.policy_scope(model_name, action.name).select(:id)

        record_exists = if action.route_type.to_s == "collection"
          scoped_model.exists?
        else
          scoped_model.where(id: current_record.id).exists?
        end

        record_exists && action.display_if.call(current_record)
      end
    end
  end
end
