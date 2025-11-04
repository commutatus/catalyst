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
          ]

          column :full_name
          column :email
          column :cm_role_name, header: 'Role'
          column :created_at, field_type: :date
          column :updated_at, field_type: :date, header: 'Last Updated At'
        end

        cm_show page_title: :full_name do
          tab :profile, '' do
            cm_section 'Dashboard' do
              chart :chart_data, chart_type: :pie_chart, x_label: 'Month', y_label: 'Count'
              metric_card :summary_data, title: 'Summary', description: 'Summary of the data'
            end
            cm_section 'Metrics', col_size: 'md-6' do
              row do
                metric_card :summary_data_two, title: 'Current Month Count', description: "This should resolve the rendering issues you were experiencing with the metric widget."
                metric_card :summary_data, title: 'Current Week Count', description: "This should resolve the rendering issues you were experiencing with the metric widget."
              end
            end

            cm_section '' do
              table 'Recent Activity', associated_model_name: 'User' do
                column :full_name
                column :email
                column :cm_role_name, header: 'Role'
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: 'Last Updated At'

                filter :created_at, :date, placeholder: 'Search by created at'
                paginate 10
                sort :created_at, 'desc'
                scope :with_role  # Apply custom scopes to filter data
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
              field :updated_at, field_type: :date, label: 'Last Updated At'
            end
          end
        end

        cm_new display_name: 'Add User', page_title: 'Add User', page_description: 'Enter all details to add User' do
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
