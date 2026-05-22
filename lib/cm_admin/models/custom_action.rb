require_relative 'actions/blocks'

module CmAdmin
  module Models
    class CustomAction < Action
      attr_accessor :modal_configuration, :url_params, :group_name, :group_icon_name, :group_icon_style, :success_message, :error_message,
                    :show_on_index

      def initialize(attributes = {}, &)
        self.show_on_index = true if show_on_index.nil?
        super
      end

      class << self
        def find_by(model, search_hash)
          model.available_actions.find { |i| i.name == search_hash[:name] }
        end
      end
    end
  end
end
