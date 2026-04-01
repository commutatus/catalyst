require 'swagger_helper'

RSpec.describe 'CM Support Tickets API', openapi_spec: 'v1/swagger.yaml' do
  path '/cm_admin/cm_api/cm_support_tickets/{id}/sync_comment' do
    post 'Syncs a comment from Bridge to the platform ticket' do
      tags 'CM Support Tickets'
      consumes 'application/json'
      produces 'application/json'
      parameter name: :id, in: :path, type: :integer, required: true,
                description: 'ID of the support ticket on the platform'

      parameter name: :body, in: :body, required: true, schema: {
        type: :object,
        properties: {
          content: { type: :string, description: 'Comment body text' },
          created_by_name: { type: :string, description: 'Display name of the commenter' },
          created_by_email: { type: :string, description: 'Email address of the commenter' },
          project_key: { type: :string, description: 'Bridge project key for validation' },
          cm_support_ticket_id: { type: :integer, description: 'ID of the platform support ticket' }
        },
        required: %w[content created_by_name created_by_email project_key cm_support_ticket_id]
      }

      response '200', 'comment synced successfully' do
        schema type: :object,
               properties: {
                 data: {
                   type: :object,
                   properties: {
                     id: { type: :integer },
                     content: { type: :string },
                     created_by_name: { type: :string },
                     created_by_email: { type: :string },
                     created_at: { type: :string, format: 'date-time' },
                     updated_at: { type: :string, format: 'date-time' }
                   }
                 },
                 errors: { type: :string, nullable: true }
               }

        let(:id) { 1 }
        let(:body) do
          {
            content: 'Investigating the issue.',
            created_by_name: 'Bridge Bot',
            created_by_email: 'bridge@example.com',
            project_key: 'your-project-key',
            cm_support_ticket_id: 1
          }
        end

        run_test!
      end

      response '422', 'invalid or missing parameters' do
        schema type: :object,
               properties: {
                 data: { type: :string, nullable: true },
                 errors: { type: :string }
               }

        let(:id) { 1 }
        let(:body) { { content: '' } }

        run_test!
      end
    end
  end
end
