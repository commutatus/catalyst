module CmAdmin
  module Models
    module Blocks
      extend ActiveSupport::Concern

      included do
        attr_accessor :menu, :title
      end

      def set_menu(state)
        self.menu = state.to_s == "on"
      end

      def set_title(name)
        self.title = name
      end

      # Evaluates a block registered with CmAdmin.define_block (or a proc) in the current DSL context,
      # so it can add actions, columns, fields or sections wherever it is called.
      # @param name [Symbol, Proc] the registered block name, or a proc to evaluate
      # @example Reusing a shared block
      #   cm_show page_title: :name do
      #     use_block :approval_actions, reject_if: ->(record) { record.pending? }
      #   end
      def use_block(name, *, **)
        block = name.is_a?(Proc) ? name : CmAdmin.find_block(name)
        instance_exec(*, **, &block)
      end
    end
  end
end
