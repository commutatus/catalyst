module Blueprints
  module CmApi
    class CmSupportTicketBlueprint < Blueprinter::Base
      fields :id, :name, :description, :priority, :created_by_id, :created_by_name, :created_by_email,
             :cm_admin_version, :browser_name, :browser_version

      field :description do |ticket|
        ticket.description.body.to_s
      end

      view :with_payload do
        field :platform_ticket_id do |ticket|
          ticket.id
        end

        field :attachments do |ticket|
          ticket.attachments.map do |attachment|
            base64_content = begin
              Base64.strict_encode64(attachment.blob.download)
            rescue StandardError
              nil
            end

            {
              filename: attachment.filename.to_s,
              content_type: attachment.content_type,
              byte_size: attachment.byte_size,
              content_base64: base64_content
            }
          end
        end

        field :project_key do |_ticket|
          CmAdmin.bridge_project_key
        end
      end
    end
  end
end
