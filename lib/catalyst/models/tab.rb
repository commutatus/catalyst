require_relative "../dsl_constants"

module Catalyst
  module Models
    class Tab
      attr_accessor :nav_item_name, :action_name, :display_if, :show_count, :relationship_type, :group_name

      VALID_RELATIONSHIP_TYPES = DslConstants::RELATIONSHIP_TYPES

      def initialize(nav_item_name, action_name, display_if, show_count, relationship_type: :has_many, group_name: nil)
        @nav_item_name = nav_item_name
        @action_name = action_name
        @display_if = display_if || ->(_arg) { true }
        @show_count = show_count
        @relationship_type = validate_relationship_type(relationship_type)
        @group_name = group_name
      end

      def has_one?
        relationship_type == :has_one
      end

      def has_many?
        relationship_type == :has_many
      end

      private

      def validate_relationship_type(type)
        type = type.to_sym if type.is_a?(String)
        return type if VALID_RELATIONSHIP_TYPES.include?(type)

        :has_many
      end
    end
  end
end
