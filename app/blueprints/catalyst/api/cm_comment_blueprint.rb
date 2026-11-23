module Blueprints
  module Catalyst::Api
    class CmCommentBlueprint < Blueprinter::Base
      fields :id, :created_by_name, :created_by_email
      field :content do |comment|
        comment.content.body.to_s
      end
      view :extended do
        fields :created_at, :updated_at
      end
      view :with_payload do
        field :cm_support_ticket_id do |comment|
          Catalyst.bridge_platform? ? comment.commentable.platform_ticket_id : comment.commentable_id
        end
        field :project_key do |comment|
          Catalyst.bridge_platform? ? comment.commentable.cm_admin_installation.project_key : Catalyst.bridge_project_key
        end
      end
    end
  end
end
