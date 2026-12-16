module Catalyst
  module Models
    module ReusableBlocks
      # Evaluates a shared block (a proc, usually a constant in an autoloaded module) in the current DSL context,
      # so it can add actions, columns, fields or sections wherever it is called.
      # @param block [Proc] the block to evaluate
      # @example Reusing a shared block
      #   show page_title: :name do
      #     use_block Catalyst::Blocks::Approval::ACTIONS, reject_if: ->(record) { record.pending? }
      #   end
      def use_block(block, *, **)
        raise ArgumentError, "use_block expects a Proc, got #{block.inspect}" unless block.is_a?(Proc)

        instance_exec(*, **, &block)
      end
    end
  end
end
