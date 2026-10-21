module CmAdmin
  module ApiToken
    extend ActiveSupport::Concern

    NAME_HELPER_TEXT = 'Provide a name to identify the purpose or usage of this API token (e.g., Production API, Staging API, Claude Connector).'.freeze
    STATUS_TAG_COLOR = { live: 'cm-badge-green', expired: 'cm-badge-red' }.freeze

    included do
      cm_admin do
        icon_name 'fa fa-key'
        actions except: %i[history mention]

        cm_index page_title: 'API Tokens' do
          filter %i[name], :search, placeholder: 'Search by Name'

          column :name
          column :token
          column :token_type_display, header: 'Token Type'
          column :status, field_type: :badge, badge_class: CmAdmin::ApiToken::STATUS_TAG_COLOR
          column :full_name, field_type: :association, association_name: 'user',
                             association_type: 'belongs_to', header: 'User Full Name', export_method: :user_full_name
          column :expires_at, field_type: :datetime
          column :created_at, field_type: :datetime
        end

        cm_show page_title: 'API Token' do
          tab :profile, '' do
            cm_section 'Token Details' do
              field :id
              field :name
              field :token
              field :status, field_type: :badge, badge_class: CmAdmin::ApiToken::STATUS_TAG_COLOR
              field :token_type_display, label: 'Token Type'
              field :full_name, field_type: :association, association_name: 'user',
                                association_type: 'belongs_to', label: 'User Full Name'
              field :expires_at, field_type: :datetime
              field :created_at, field_type: :datetime
            end
          end
        end

        cm_new page_title: 'Add API Token', page_description: 'Enter all details to add API Token' do
          cm_section 'Token Details' do
            form_field :name, input_type: :string, is_required: true, html_attrs: { maxlength: 100 },
                              helper_text: CmAdmin::ApiToken::NAME_HELPER_TEXT
            form_field :token_type, input_type: :single_select, collection: [['PAT', 'pat']]
            form_field :expires_at, input_type: :date_time
          end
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
