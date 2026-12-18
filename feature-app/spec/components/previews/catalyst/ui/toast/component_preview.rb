module Catalyst
  module UI
    module Toast
      # Catalyst shows the page's toast with bootstrap.Toast on load. Previews turn autohide off
      # so the toast stays on screen.
      class ComponentPreview < ViewComponent::Preview
        # @param message text
        # @param type select { choices: [success, danger, warning, info] }
        def playground(message: "Leave request was successfully updated.", type: :success)
          render Component.new(message:, type: type.to_sym, autohide: false)
        end

        def success
          render Component.new(message: "Leave request was successfully updated.", type: :success, autohide: false)
        end

        def danger
          render Component.new(message: "Start date must be before end date.", type: :danger, autohide: false)
        end

        def warning
          render Component.new(message: "This employee has pending reimbursements.", type: :warning, autohide: false)
        end

        def info
          render Component.new(message: "Signed in successfully.", type: :info, autohide: false)
        end

        def with_icon
          render Component.new(message: "Leave request was approved.", type: :success, icon: "fa fa-circle-check",
            autohide: false)
        end

        def with_link
          render Component.new(message: "Leave request was created. <a class='toast-link' href='#'>View now.</a>",
            type: :success, autohide: false)
        end
      end
    end
  end
end
