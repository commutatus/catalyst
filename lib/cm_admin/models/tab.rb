module CmAdmin
  module Models
    class Tab
      attr_accessor :nav_item_name, :action_name, :display_if, :show_count, :relationship_type

      VALID_RELATIONSHIP_TYPES = %i[has_many has_one].freeze

      def initialize(nav_item_name, action_name, display_if, show_count, relationship_type: :has_many)
        @nav_item_name = nav_item_name
        @action_name = action_name
        @display_if = display_if || ->(_arg) { true }
        @show_count = show_count
        @relationship_type = validate_relationship_type(relationship_type)
      end

      # rubocop:disable Naming/PredicateName
      def has_one?
        relationship_type == :has_one
      end

      def has_many?
        relationship_type == :has_many
      end
      # rubocop:enable Naming/PredicateName

      private

      def validate_relationship_type(type)
        type = type.to_sym if type.is_a?(String)
        return type if VALID_RELATIONSHIP_TYPES.include?(type)

        :has_many
      end
    end
  end
end
