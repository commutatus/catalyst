module Catalyst
  module Admin::BotTranscription
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {pending: "ct-badge-yellow", success: "ct-badge-green", failed: "ct-badge-red"}.freeze

    included do
      catalyst do
        actions only: %i[index show history]
        icon_name "fa-regular fa-microphone"
        display_name "Catalyst AI Transcriptions"
        policy_scopes [{display_name: "User Only", scope_name: :only_current_user}]

        index do
          page_title "Catalyst AI Transcriptions"

          eager_load_associations %i[user ct_bot_conversation]

          column :id
          column :full_name, field_type: :association, association_name: "user",
            association_type: "belongs_to", header: "User"
          column :title, field_type: :association, association_name: "ct_bot_conversation",
            association_type: "belongs_to", header: "Conversation"
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :text
          column :total_cost, field_type: :money, header: "Total Cost (USD)"
          column :created_at, field_type: :datetime
          column :completed_at, field_type: :datetime
        end

        show page_title: :id do
          tab :profile, "" do
            section "Transcription Details" do
              field :full_name, field_type: :association, association_name: "user",
                association_type: "belongs_to", label: "User"
              field :title, field_type: :association, association_name: "ct_bot_conversation",
                association_type: "belongs_to", label: "Conversation"
              field :id, field_type: :association, association_name: "ct_bot_message",
                association_type: "belongs_to", label: "Message"
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :text
              field :error_message
              field :audio, field_type: :attachment
              field :total_cost, label: "Total Cost (USD)"
            end
            section "Log Details" do
              field :request_id
              field :created_at, field_type: :datetime
              field :completed_at, field_type: :datetime
              field :updated_at, field_type: :datetime, label: "Last Updated At"
            end
          end

          tab :cost_trackings, "cost_trackings", associated_model: "ruby_llm_usages",
            layout_type: "ct_association_index", associated_model_name: "Catalyst::RubyLlmUsage" do
            column :id
            column :operation
            column :provider
            column :model
            column :status, field_type: :badge, badge_class: Catalyst::Admin::RubyLlmUsage::STATUS_TAG_COLOR
            column :input_tokens, field_type: :integer
            column :output_tokens, field_type: :integer
            column :thinking_tokens, field_type: :integer
            column :total_cost, field_type: :decimal, precision: 6, header: "Total Cost (USD)"
            column :created_at, field_type: :datetime
          end
        end
      end
    end
  end
end
