module CmAdmin
  module CtCostTracking
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {
      pending: 'cm-badge-yellow',
      succeeded: 'cm-badge-green',
      failed: 'cm-badge-red',
      cancelled: 'cm-badge-gray'
    }.freeze

    included do
      cm_admin do
        actions only: %i[index show history]
        display_name 'Cost Tracking'
        icon_name 'fa-solid fa-money-bill'
        policy_scopes [{ display_name: 'User Only', scope_name: :only_current_user }]

        cm_index do
          page_title 'Cost Trackings'

          filter :model, :multi_select, placeholder: 'Model', display_name: 'Model',
                                        helper_method: :ct_cost_tracking_model_options
          filter :provider, :multi_select, placeholder: 'Provider', display_name: 'Provider',
                                           helper_method: :ct_cost_tracking_provider_options

          column :id
          column [{ ct_bot_message: 'id' }], header: 'Trackable', field_type: :association,
                                             association_name: 'trackable', association_type: 'polymorphic'
          column :provider
          column :model
          column :input_tokens, field_type: :integer
          column :output_tokens, field_type: :integer
          column :cache_read_tokens, field_type: :integer
          column :thinking_tokens, field_type: :integer
          column :total_cost, header: 'Total Cost', field_type: :money
          column :created_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
        end

        cm_show page_title: :id do
          tab :profile, '' do
            cm_section 'Usage Details' do
              field [{ ct_bot_message: 'id' }], label: 'Trackable', field_type: :association,
                                                association_name: 'trackable', association_type: 'polymorphic'
              field :provider
              field :model
              field :input_tokens, field_type: :integer
              field :output_tokens, field_type: :integer
              field :cache_read_tokens, field_type: :integer
              field :thinking_tokens, field_type: :integer
              field :total_cost, label: 'Total Cost'
            end
            cm_section 'Request Details' do
              field :details
              field :request_payload_json, label: 'Request Payload'
            end
            cm_section 'Log Details' do
              field :created_at, field_type: :datetime
              field :updated_at, field_type: :datetime, label: 'Last Updated At'
            end
          end
        end
      end
    end
  end
end
