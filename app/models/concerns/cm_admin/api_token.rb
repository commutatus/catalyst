module CmAdmin
  module ApiToken
    extend ActiveSupport::Concern

    NAME_HELPER_TEXT = 'Provide a name to identify the purpose or usage of this API token (e.g., Production API, Staging API, Claude Connector).'.freeze
    STATUS_TAG_COLOR = { live: 'cm-badge-green', expired: 'cm-badge-red' }.freeze

    included do
      cm_admin do
        icon_name 'fa fa-key'
        display_name 'API Tokens'
        actions except: %i[history mention]
        policy_scopes [
          { scope_name: 'user_only', display_name: 'User Only' },
          { scope_name: 'pat', display_name: 'PAT Only' }
        ]

        cm_index page_title: 'API Tokens' do
          filter %i[name], :search, placeholder: 'Search by Name'

          column :name
          column :token
          column :token_type_display, header: 'Token Type'
          column :status, field_type: :badge, badge_class: CmAdmin::ApiToken::STATUS_TAG_COLOR
          column :full_name, field_type: :association, association_name: 'user',
                             association_type: 'belongs_to', header: 'User Name', export_method: :user_full_name
          column :expires_at, field_type: :datetime
          column :created_at, field_type: :datetime
        end

        cm_show page_title: :cm_display_name do
          tab :profile, '' do
            custom_action name: 'mark_expired', display_name: 'Expire', route_type: 'member', verb: 'patch',
                          icon_name: 'fa-solid fa-triangle-exclamation', path: ':id/mark_expired', display_type: :modal,
                          display_if: lambda(&:live?),
                          modal_configuration: { title: 'Expire Token',
                                                 confirmation_text: 'Expire Token' } do
              api_token = ::ApiToken.find(params[:id])
              api_token.update!(status: :expired, expires_at: Time.current)
              api_token
            end
            @action.alert_box body: 'Manually expiring this token will affect active connections. The token can be re-enabled by editing it and setting a future expiry date.',
                              type: :warning

            cm_section 'Token Details' do
              field :id
              field :name
              field :token
              field :status, field_type: :badge, badge_class: CmAdmin::ApiToken::STATUS_TAG_COLOR
              field :token_type_display, label: 'Token Type'
              field :full_name, field_type: :association, association_name: 'user',
                                association_type: 'belongs_to', label: 'User Name'
              field :expires_at, field_type: :datetime
              field :created_at, field_type: :datetime
            end
          end
        end

        cm_new page_title: 'Add API Token', page_description: 'Enter all details to add API Token' do
          cm_section 'Token Details', dynamic_fields: lambda { |api_token, assoc_record|
            api_token.user_id = assoc_record.is_a?(User) ? assoc_record.id : ::Current.user.id

            form_field :user_id, input_type: :hidden, default_value: api_token.user_id
            form_field :name, input_type: :string, is_required: true, html_attrs: { maxlength: 100 },
                              helper_text: CmAdmin::ApiToken::NAME_HELPER_TEXT
            form_field :token_type, input_type: :single_select, collection: [%w[PAT pat]]
            form_field :expires_at, input_type: :date_time
          }
        end

        cm_edit page_title: 'Edit API Token', page_description: 'Enter all details to edit API Token' do
          cm_section 'Token Details' do
            form_field :name, input_type: :string, is_required: true, html_attrs: { maxlength: 100 },
                              helper_text: CmAdmin::ApiToken::NAME_HELPER_TEXT
            form_field :expires_at, input_type: :date_time,
                                    helper_text: 'Set a new expiry date to extend or rotate the token validity.'
          end
        end
      end
    end
  end
end
