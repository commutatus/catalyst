module CmAdmin
  module CmSupportTicket
    extend ActiveSupport::Concern
    PLATFORM_STATUS_TAG_COLOR = { submitted: 'active-one', in_progress: 'active-two', waiting_for_your_response: 'active-three', resolved: 'active-four',
                                  closed: 'completed' }.freeze
    BRIDGE_STATUS_TAG_COLOR = { new_ticket: 'active-one', investigating: 'active-two', waiting_for_info: 'active-three', resolved_ticket: 'active-four',
                                done: 'completed' }.freeze
    PRIORITY_TAG_COLOR = { low: 'active-one', medium: 'active-two', high: 'active-three', critical: 'danger' }.freeze
    TASK_STATUS_TAG_CLASS = { unassigned: 'neutral', to_do: 'active-one', in_progress: 'active-two',
                         pr_review: 'active-three', staging: 'active-four', beta: 'active-five',
                         completed: 'completed' }.freeze
    TASK_PRIORITY_TAG_CLASS = { low: 'active-one', medium: 'active-two', high: 'active-three' }.freeze
    TASK_INVOICE_STATUS_TAG_CLASS = { not_to_be_invoiced: 'neutral', not_ready: 'active-one',
                                 ready_for_invoicing: 'active-two', invoiced: 'completed' }.freeze

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-life-ring'
        self.comments_tab = { mentions_model: ::User, position: 1, default_scopes: %i[active] }

        set_policy_scopes [
          { scope_name: 'by_current_user', display_name: 'User Only' },
          { scope_name: 'assigned_to_user', display_name: 'Assignee Only' }
        ]

        cm_index do
          page_title 'Support Tickets'

          filter %i[id name], :search, placeholder: 'Search'
          filter :platform_status, :single_select, placeholder: 'Status',
                                                   collection: [['Submitted', 'submitted'], ['In Progress', 'in_progress'], ['Waiting for Response', 'waiting_for_your_response'], ['Resolved', 'resolved'], ['Closed', 'closed']]
          filter :priority, :single_select, placeholder: 'Priority',
                                            collection: [%w[Low low], %w[Medium medium], %w[High high], %w[Critical critical]]
          filter :assignee_filter, :multi_select, display_name: 'Assignees', helper_method: :employee_list_for_select,
                                                  filter_with: :assignee_filter, active_by_default: true, display_if: lambda { |obj|
                                                                                                            ::CmSupportTicket.bridge_platform?
          }
          filter :project_filter, :multi_select, display_name: 'Projects', helper_method: :installation_list_for_select,
                                                 filter_with: :project_filter, active_by_default: true, display_if: lambda { |obj|
                                                                                                            ::CmSupportTicket.bridge_platform?
          }
          filter :created_by_id, :single_select, placeholder: 'Created by',
                                                 helper_method: :all_users, display_if: ->(obj) { ::CmSupportTicket.bridge_platform? == false }
          filter :updated_at, :date, placeholder: 'Updated at'

          sort_column :created_at
          sort_direction :desc

          action_group 'Status', icon_name: 'fa-light fa-arrow-progress' do
            custom_action name: 'investigating', route_type: 'member', verb: 'post', path: ':id/investigating',
                          display_type: :button, icon_name: 'fa-solid fa-magnifying-glass', display_if: ->(obj) { ::CmSupportTicket.bridge_platform? } do
              ticket = ::CmSupportTicket.find(params[:id])
              ticket.move_to_investigating
              ticket
            end
            custom_action name: 'waiting_for_info', route_type: 'member', verb: 'post', path: ':id/waiting_for_info',
                          display_type: :button, icon_name: 'fa-solid fa-solid fa-pause', display_if: ->(obj) { ::CmSupportTicket.bridge_platform? } do
              ticket = ::CmSupportTicket.find(params[:id])
              ticket.move_to_waiting_for_info
              ticket
            end
            custom_action name: 'resolved', route_type: 'member', verb: 'post', path: ':id/resolved',
                          display_type: :button, icon_name: 'fa-regular fa-circle-check', display_if: ->(obj) { ::CmSupportTicket.bridge_platform? } do
              ticket = ::CmSupportTicket.find(params[:id])
              ticket.move_to_resolved
              ticket
            end
            custom_action name: 'done', route_type: 'member', verb: 'post', path: ':id/done',
                          display_type: :button, icon_name: 'fa-solid fa-circle-check', display_if: ->(obj) { ::CmSupportTicket.bridge_platform? } do
              ticket = ::CmSupportTicket.find(params[:id])
              ticket.move_to_done
              ticket
            end
          end

          column :id
          column :name
          column :platform_status, field_type: :tag, tag_class: PLATFORM_STATUS_TAG_COLOR, header: 'Status', display_if: lambda { |_|
            ::CmSupportTicket.bridge_platform? == false
          }
          column :priority, field_type: :tag, tag_class: PRIORITY_TAG_COLOR, header: 'Priority'
          column :bridge_status, field_type: :tag, tag_class: BRIDGE_STATUS_TAG_COLOR, display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
          column :assignee_names, header: 'Assignees', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
          column :cm_admin_installation_installation_name, header: 'Project', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
          column :created_by_name, header: 'Created By'
          column :created_at, field_type: :date, format: '%d %b, %Y'
        end

        cm_show page_title: :name do
          custom_action name: 'assignee_update', display_name: 'Assignee', verb: 'post', route_type: 'member',
                        icon_name: 'fa-regular fa-user', display_type: :form_modal, path: ':id/assignee_update',
                        display_if: ->(record) { ::CmSupportTicket.bridge_platform? },
                        modal_configuration: { title: 'Select Assignees', confirmation_text: 'Submit' } do
            form do
              cm_section '' do
                alert_box body: "An email notification will be sent to each assignee",
                          type: :info
                form_field :assignee_ids, input_type: :multi_select, helper_method: :select_options_for_active_employee,
                                          label: 'Assignees', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
              end
            end
            on_submit do
              @cm_support_ticket = ::CmSupportTicket.find(params[:id])
              @cm_support_ticket.update!(assignee_ids: params.dig(:cm_support_ticket, :assignee_ids))
              @cm_support_ticket
            end
          end
          tab :profile, '' do
            cm_show_section 'Support Ticket Details' do
              field :id
              field :name
              field :description
              field :project, field_type: :custom, helper_method: :link_to_project, display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
              field :assignee_names, label: 'Assignees', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
              field :priority, field_type: :tag, tag_class: PRIORITY_TAG_COLOR
              field :bridge_status, field_type: :tag, tag_class: BRIDGE_STATUS_TAG_COLOR, display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
              field :platform_status, field_type: :tag, tag_class: PLATFORM_STATUS_TAG_COLOR
              field :attachments, field_type: :attachment
            end

            cm_show_section 'Metadata' do
              field :cm_admin_version
              field :browser_name
              field :browser_version
              field :platform_ticket_id, field_type: :custom, helper_method: :link_to_platform_ticket, label: 'Platform Ticket', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
              field :installation_name, field_type: :association, association_name: 'cm_admin_installation', association_type: 'belongs_to', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
            end

            cm_show_section 'Log Details' do
              field :created_by_email, label: 'Created By Email', display_if: ->(_) { ::CmSupportTicket.bridge_platform? }
              field :created_by_name, label: 'Created By'
              field :created_at, field_type: :date, format: '%d %b, %Y'
              field :updated_by_name, label: 'Updated By'
              field :updated_at, field_type: :date, format: '%d %b, %Y'
            end
          end
          tab :tasks, 'tasks', associated_model: 'tasks', layout_type: 'cm_association_index', display_if: ->(_) { ::CmSupportTicket.bridge_platform? } do
            column :formatted_id, header: 'ID'
            column :title, no_wrap: true
            column :task_type, field_type: :enum
            column :assignee_names, header: 'Assignees'
            column :due_date, field_type: :date, format: '%d %b, %Y'
            column :status, field_type: :tag, tag_class: TASK_STATUS_TAG_CLASS
            column :total_time_tracked, header: 'Time Tracked'
            column :project_category_name, header: 'Project Category', no_wrap: true
            column :company_name, header: 'Client'
            column :priority, field_type: :tag, tag_class: TASK_PRIORITY_TAG_CLASS
            column :time_tracked, header: 'Time Tracked (without subtasks)'
            column :hourly_rate, header: 'Hourly Rate'
            column :invoice_number
            column :invoice_currency_display_name, header: 'Invoice Amount Currency'
            column :invoice_amount
            column :invoice_status, field_type: :tag, tag_class: TASK_INVOICE_STATUS_TAG_CLASS
            column :created_by_full_name, header: 'Created By'
            column :created_at, field_type: :date, format: '%d %b, %Y'
            column :updated_by_full_name, header: 'Updated By'
            column :updated_at, field_type: :date, format: '%d %b, %Y'
          end
        end

        cm_new page_title: 'Add Support Ticket', page_description: 'Enter all details to add support ticket' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :description, input_type: :rich_text
            form_field :priority, input_type: :single_select, helper_method: :priority_options
            form_field :attachments, input_type: :multi_file_upload
            form_field :browser_name, input_type: :hidden
            form_field :browser_version, input_type: :hidden
            form_field :cm_admin_version, input_type: :hidden, default_value: proc { CmAdmin::VERSION }
          end
        end

        cm_edit page_title: 'Edit Support Ticket', page_description: 'Enter all details to edit support ticket', display_if: ->(_) { false } do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :description, input_type: :rich_text
            form_field :attachments, input_type: :multi_file_upload
            form_field :browser_name, input_type: :hidden
            form_field :browser_version, input_type: :hidden
          end
        end

        cm_destroy display_if: ->(_) { false }
      end
    end
  end
end
