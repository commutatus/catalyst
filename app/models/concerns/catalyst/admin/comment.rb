module Catalyst
  module Admin::Comment
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        icon_name "fa fa-database"
        visible_on_sidebar false
        policy_scopes [{scope_name: "by_current_user", display_name: "User Only"}]

        index do
          page_title "Comments"

          custom_action name: "comments_create", route_type: "collection", verb: "post", path: "create",
            display_type: :route do
            content = params.dig("ct_comment", "content")
            commentable_type = params.dig("ct_comment", "commentable_type")
            commentable_id = params.dig("ct_comment", "commentable_id")

            commentable = ::Catalyst::Authorization.find_commentable!(commentable_type, commentable_id)

            comment = ::Catalyst::Comment.new(content:, commentable:)
            comment.commenter = ::Current.user
            comment.save!
            comment
          end

          column :content
        end
      end
    end
  end
end
