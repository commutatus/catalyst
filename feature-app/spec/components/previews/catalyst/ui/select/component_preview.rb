module Catalyst
  module UI
    module Select
      class ComponentPreview < ViewComponent::Preview
        def playground
          render Component.new(name: "status", value: "draft", placeholder: "Select status",
            options: [["Draft", "draft"], ["Published", "published"], ["Archived", "archived"]])
        end

        def multiple
          render Component.new(name: "tag_ids", multiple: true, value: ["urgent"], placeholder: "Select tags",
            options: [["Urgent", "urgent"], ["Important", "important"], ["Later", "later"]])
        end

        def with_option_attributes
          render Component.new(name: "sort_column", value: "name", placeholder: "Select Column",
            options: [["Name", "name", {data: {sort_datatype: "string", display_name: "Name"}}],
              ["Created At", "created_at", {data: {sort_datatype: "date", display_name: "Created At"}}]])
        end
      end
    end
  end
end
