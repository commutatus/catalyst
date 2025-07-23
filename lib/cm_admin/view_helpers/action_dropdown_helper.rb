module CmAdmin
  module ViewHelpers
    module ActionDropdownHelper
      def available_actions(cm_model, ar_object, action_type)
        if action_type.eql?('custom_actions')
          cm_model.available_actions.select do |act|
            act if act.route_type&.to_sym.eql?(:member) &&
                   %i[button modal form_modal].include?(act.display_type)
          end
        elsif has_valid_policy(ar_object, action_type)
          cm_model.available_actions.select do |act|
            act if act.action_type&.to_sym.eql?(:default) &&
                   act.name.eql?(action_type)
          end
        end
      end
    end
  end
end
