module CmAdmin
  module ApiToken
    extend ActiveSupport::Concern

    NAME_HELPER_TEXT = 'Provide a name to identify the purpose or usage of this API token (e.g., Production API, Staging API, Claude Connector).'.freeze

    included do
      cm_admin do
        icon_name 'fa fa-key'
        display_name 'API Tokens'
        actions except: %i[history mention]
        policy_scopes [
          { scope_name: 'user_only', display_name: 'User Only' },
          { scope_name: 'pat', display_name: 'Personal Access Token Only' }
        ]

        cm_index page_title: 'API Tokens' do
          filter %i[name], :search, placeholder: 'Search by Name'

          column :name
          column :token
          column :token_type, field_type: :enum
          column :status, field_type: :badge
          column :user_full_name
          column :expires_at, field_type: :datetime
          column :created_at, field_type: :datetime
        end

        cm_show page_title: 'API Token' do
          tab :profile, '' do
            cm_section 'Token Details' do
              field :id
              field :name
              field :token
              field :status, field_type: :badge
              field :token_type, field_type: :enum
              field :user_full_name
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
            form_field :token_type, input_type: :single_select, collection: [['Personal Access Token', 'pat']]
            form_field :expires_at, input_type: :date_time
          }
        end

        cm_edit page_title: 'Edit API Token', page_description: 'Enter all details to edit API Token' do
          cm_section 'Token Details' do
            form_field :name, input_type: :string, is_required: true, html_attrs: { maxlength: 100 },
                              helper_text: CmAdmin::ApiToken::NAME_HELPER_TEXT
          end
        end
      end
    end
  end
end
