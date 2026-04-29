module CmAdmin
  module ApiToken
    extend ActiveSupport::Concern

    included do
      cm_admin do
        set_icon 'fa fa-key'
        actions except: %i[edit update history mention]

        cm_index page_title: 'API Tokens' do
          column :token
          column :token_type, field_type: :enum
          column :status, field_type: :tag
          column :user_full_name
          column :expires_at
          column :created_at
        end

        cm_show page_title: 'API Token' do
          tab :profile, '' do
            cm_section 'Token Details' do
              field :token
              field :status, field_type: :tag
              field :token_type, field_type: :enum
              field :user_full_name
              field :expires_at
              field :created_at
              field :updated_at
            end
          end
        end

        cm_new page_title: 'Add API Token', page_description: 'Enter all details to add API Token' do
          cm_section 'Token Details' do
            form_field :token_type, input_type: :single_select
            form_field :expires_at, input_type: :date_time
          end
        end
      end
    end
  end
end
