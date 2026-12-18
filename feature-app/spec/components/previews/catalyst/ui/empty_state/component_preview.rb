module Catalyst
  module UI
    module EmptyState
      class ComponentPreview < ViewComponent::Preview
        # @param title text
        # @param description textarea
        # @param icon text
        def playground(title: "No Record Added Yet", description: "Create a record to manage and view its details directly within this section.", icon: "fa-regular fa-file-circle-plus")
          render_with_template(locals: {title:, description:, icon:})
        end

        def without_actions
          render Component.new(title: "Permission Denied", description: "You do not have permission to view this record.", icon: "fa-regular fa-lock")
        end
      end
    end
  end
end
