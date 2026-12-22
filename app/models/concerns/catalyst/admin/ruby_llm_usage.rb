module Catalyst
  module Admin::RubyLlmUsage
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {
      pending: "ct-badge-yellow",
      succeeded: "ct-badge-green",
      failed: "ct-badge-red",
      cancelled: "ct-badge-gray"
    }.freeze

    included do
      catalyst do
        actions only: %i[index show]
        icon_name "fa-solid fa-coins"
        display_name "LLM Usages"
        policy_scopes [{display_name: "User Only", scope_name: :only_current_user}]
        visible_on_sidebar false

        index do
          page_title "LLM Usages"

          column :id
          column :operation
          column :provider
          column :model
          column :status, field_type: :badge, badge_class: Catalyst::Admin::RubyLlmUsage::STATUS_TAG_COLOR
          column :input_tokens, field_type: :integer
          column :output_tokens, field_type: :integer
          column :cache_read_tokens, field_type: :integer
          column :cache_write_tokens, field_type: :integer
          column :thinking_tokens, field_type: :integer
          column :total_cost, field_type: :decimal, precision: 6, header: "Total Cost (USD)"
          column :created_at, field_type: :datetime
        end

        show page_title: :id do
          tab :profile, "" do
            section "Usage Details" do
              field :operation
              field :provider
              field :model
              field :status, field_type: :badge, badge_class: Catalyst::Admin::RubyLlmUsage::STATUS_TAG_COLOR
              field :input_tokens, field_type: :integer
              field :output_tokens, field_type: :integer
              field :cache_read_tokens, field_type: :integer
              field :cache_write_tokens, field_type: :integer
              field :thinking_tokens, field_type: :integer
              field :characters, field_type: :integer
              field :audio_seconds, field_type: :decimal
              field :search_units, field_type: :integer
              field :total_cost, field_type: :decimal, precision: 6, label: "Total Cost (USD)"
            end
            section "Request Details" do
              field :request_payload_json, label: "Request Payload (JSON)"
            end
            section "Log Details" do
              field :created_at, field_type: :datetime
              field :updated_at, field_type: :datetime, label: "Last Updated At"
            end
          end
        end
      end
    end
  end
end
