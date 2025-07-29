module CmAdmin
  module User
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = {active: 'completed', disabled: 'danger'}.freeze
    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-user'
        cm_index do
          filter %i[email first_name last_name], :search, placeholder: 'Search'
          filter :cm_role_id, :single_select, helper_method: :select_options_for_cm_role, placeholder: 'Role', display_name: 'Role'

          sortable_columns [
            { column: 'updated_at', display_name: 'Last Updated At' },
            { column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc' },
            { column: 'last_active_at', display_name: 'Last Active At' }
          ]

          column :full_name
          column :email
          column :cm_role_name, header: 'Role'
          column :created_at, field_type: :date
          column :updated_at, field_type: :date, header: 'Last Updated At'
          column :last_active_at, header: 'Last Active At', field_type: :date
        end

        cm_show page_title: :full_name do
          tab :profile, '' do
            cm_dashboard do
              dashboard "User Dashboard", auto_render: true do
                widget :user_details do
                  cm_section "User Activity" do
                    chart "Signups Per Day", type: :line, data: ->(_record) { User.all.count }
                    metric "Total Users", value: ->(_record) { User.all.count }
                  end
                end
              end
            end
            cm_show_section 'User Details' do
              field :first_name
              field :last_name
              field :email
              field :cm_role_name, label: 'Role'
            end
            cm_show_section 'Log Details' do
              field :created_at, field_type: :date
              field :created_by_full_name, label: 'Created By'
              field :updated_at, field_type: :date, label: 'Last Updated At'
              field :updated_by_full_name, label: 'Last Updated By'
              field :last_active_at, label: 'Last Active At', field_type: :date
            end
          end
        end

        cm_new page_title: 'Add User', page_description: 'Enter all details to add User' do
          cm_section 'Details' do
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :email, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
                                    label: 'Role', placeholder: 'Select Role'
          end
        end

        cm_edit page_title: 'Edit User', page_description: 'Enter all details to edit User' do
          cm_section 'Details' do
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :email, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
                                    label: 'Role', placeholder: 'Select Role'
          end
        end
      end
    end
  end
end
