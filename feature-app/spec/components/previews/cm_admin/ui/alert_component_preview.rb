module CmAdmin
  module UI
    class AlertComponentPreview < ViewComponent::Preview
      # @param header text
      # @param body textarea
      # @param type select { choices: [info, success, warning, danger] }
      def playground(header: "Heads up", body: "This record is <strong>locked</strong> for editing.", type: :info)
        render AlertComponent.new(header:, body:, type: type.to_sym)
      end

      def success
        render AlertComponent.new(header: "Saved", body: "The leave request was approved.", type: :success)
      end

      def warning
        render AlertComponent.new(header: "Attention", body: "This employee has pending reimbursements.", type: :warning)
      end

      def danger
        render AlertComponent.new(header: "Unable to save", body: "Start date must be before end date.", type: :danger)
      end

      def with_block_body
        render AlertComponent.new(header: "Export scope", type: :info) do
          "Only the selected rows will be exported."
        end
      end
    end
  end
end
