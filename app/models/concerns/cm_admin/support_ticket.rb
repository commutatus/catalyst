module CmAdmin
  module SupportTicket
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-life-ring'

        cm_index do
          page_title 'Support Tickets'

          filter %i[name description], :search, placeholder: 'Search'
          filter :created_at, :date, placeholder: 'Created at'
          filter :updated_at, :date, placeholder: 'Updated at'

          sort_column :created_at
          sort_direction :desc

          column :id
          column :name
          column :created_by_name
          column :cm_admin_version
          column :browser_name
          column :browser_version
          column :cm_bridge_ticket_id
          column :platform_ticket_id
          column :created_at, field_type: :date, format: '%d %b, %Y'
        end

        cm_show page_title: :name do
          tab :profile, '' do
            cm_show_section 'Support Ticket Details' do
              field :id
              field :name
              field :description
              field :attachments, field_type: :attachment
            end

            cm_show_section 'Metadata' do
              field :created_by_id
              field :created_by_name
              field :cm_admin_version
              field :browser_name
              field :browser_version
              field :cm_bridge_ticket_id
              field :platform_ticket_id
              field :cm_admin_installation_id
            end

            cm_show_section 'Log Details' do
              field :created_at, field_type: :date, format: '%d %b, %Y'
              field :updated_at, field_type: :date, format: '%d %b, %Y'
            end
          end
        end

        cm_new page_title: 'Add Support Ticket', page_description: 'Enter all details to add support ticket' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :description, input_type: :rich_text
            form_field :attachments, input_type: :multi_file_upload
            form_field :browser_name, input_type: :hidden
            form_field :browser_version, input_type: :hidden
          end
        end

        cm_edit page_title: 'Edit Support Ticket', page_description: 'Enter all details to edit support ticket' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :description, input_type: :rich_text
            form_field :attachments, input_type: :multi_file_upload
            form_field :browser_name, input_type: :hidden
            form_field :browser_version, input_type: :hidden
          end
        end
      end
    end
  end
end
