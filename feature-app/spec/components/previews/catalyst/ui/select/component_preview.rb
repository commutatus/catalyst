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

        def with_badge_colors
          render Component.new(name: "status", multiple: true, value: ["published"], placeholder: "Select status",
            options: [["Draft", "draft", {badge_class: "ct-badge-blue"}], ["Published", "published", {badge_class: "ct-badge-green"}],
              ["Archived", "archived", {badge_class: "ct-badge-gray"}]])
        end
      end
    end
  end
end
