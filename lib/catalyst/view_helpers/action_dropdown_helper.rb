module Catalyst
  module ViewHelpers
    module ActionDropdownHelper
      def available_actions(ct_model, ar_object, action_type)
        if action_type.eql?("custom_actions")
          ct_model.available_actions.select do |act|
            act.route_type&.to_sym.eql?(:member) &&
              act.show_on_index &&
              %i[link button modal form_modal].include?(act.display_type) &&
              Catalyst::Authorization.allowed?(ar_object.class.name, ar_object, act.name)
          end
        elsif Catalyst::Authorization.allowed?(ar_object.class.name, ar_object, action_type)
          ct_model.available_actions.select do |act|
            act if act.action_type&.to_sym.eql?(:default) &&
              act.name.eql?(action_type)
          end
        end
      end

      def row_action_available?(ct_model, ar_collection)
        return false unless ct_model

        ar_collection.data.any? do |ar_object|
          %w[edit destroy].any? { |type| available_actions(ct_model, ar_object, type).present? } ||
            available_actions(ct_model, ar_object, "custom_actions").any? { |action| action.display_if.call(ar_object) }
        end
      end
    end
  end
end
