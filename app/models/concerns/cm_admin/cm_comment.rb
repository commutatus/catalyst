module CmAdmin
  module CmComment
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-database'
        visible_on_sidebar false
        set_policy_scopes [{ scope_name: 'by_current_user', display_name: 'User Only Comment' }]

        cm_index do
          page_title 'Comments'

          custom_action name: 'comments_create', route_type: 'collection', verb: 'post', path: 'create',
                        display_type: :route do
            content = params.dig('cm_comment', 'content')
            commentable_type = params.dig('cm_comment', 'commentable_type')
            commentable_id = params.dig('cm_comment', 'commentable_id')

            comment = ::CmComment.new(content:, commentable_type:, commentable_id:)
            comment.commenter = Current.user
            comment.save!
            comment
          end

          column :content
        end
      end
    end
  end
end
