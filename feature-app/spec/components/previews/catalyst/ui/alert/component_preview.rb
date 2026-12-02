module Catalyst
  module UI
    module Alert
      class ComponentPreview < ViewComponent::Preview
        # @param header text
        # @param body textarea
        # @param type select { choices: [info, primary, secondary, accent, success, warning, danger, inverse] }
        def playground(header: "Heads up", body: "This record is <strong>locked</strong> for editing.", type: :info)
          render Component.new(header:, body:, type: type.to_sym)
        end

        def success
          render Component.new(header: "Saved", body: "The leave request was approved.", type: :success)
        end

        def warning
          render Component.new(header: "Attention", body: "This employee has pending reimbursements.", type: :warning)
        end

        def danger
          render Component.new(header: "Unable to save", body: "Start date must be before end date.", type: :danger)
        end

        def with_block_body
          render Component.new(header: "Export scope", type: :info) do
            "Only the selected rows will be exported."
          end
        end
      end
    end
  end
end
