module Catalyst
  module Admin::BotMessage
    extend ActiveSupport::Concern

    ROLE_TAG_COLOR = {user: "ct-badge-blue", assistant: "ct-badge-purple", system: "ct-badge-gray",
                      tool: "ct-badge-cyan"}.freeze
    STATUS_TAG_COLOR = {pending: "ct-badge-yellow", success: "ct-badge-green", failed: "ct-badge-red"}.freeze

    included do
      catalyst do
        actions only: %i[index show history]
        icon_name "fa-regular fa-message"
        display_name "Catalyst AI Messages"
        policy_scopes [{display_name: "User Only", scope_name: :only_current_user}]
        visible_on_sidebar false

        index do
          page_title "Catalyst AI Messages"

          eager_load_associations [:rich_text_content, {attachments_attachments: :blob}]

          column :id
          column :title, field_type: :association, association_name: "ct_bot_conversation",
            association_type: "belongs_to", header: "Conversation"
          column :role, field_type: :badge, badge_class: ROLE_TAG_COLOR
          column :content, field_type: :custom, helper_method: :ct_bot_message_content
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :read, field_type: :boolean
          column :total_cost, field_type: :money, header: "Total Cost (USD)"
          column :created_at, field_type: :datetime
          column :completed_at, field_type: :datetime
        end

        show page_title: :id do
          tab :profile, "" do
            section "Message Details" do
              field :title, field_type: :association, association_name: "ct_bot_conversation",
                association_type: "belongs_to", label: "Conversation"
              field :role, field_type: :badge, badge_class: ROLE_TAG_COLOR
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :read, field_type: :boolean
              field :content, field_type: :custom, helper_method: :ct_bot_message_content
              field :attachments, field_type: :attachment
              field :total_cost, label: "Total Cost (USD)"
            end
            section "Log Details" do
              field :created_at, field_type: :datetime
              field :completed_at, field_type: :datetime
              field :updated_at, field_type: :datetime, label: "Last Updated At"
            end
          end

          tab :transcriptions, "ct_bot_transcriptions", associated_model: "ct_bot_transcriptions",
            layout_type: "ct_association_index", associated_model_name: "Catalyst::BotTranscription" do
            column :id
            column :status, field_type: :badge, badge_class: Catalyst::Admin::BotTranscription::STATUS_TAG_COLOR
            column :text
            column :total_cost, field_type: :money, header: "Total Cost"
            column :created_at, field_type: :datetime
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
