module Catalyst
  module Admin::BotConversation
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: %i[index show history]
        icon_name "fa-regular fa-comments"
        display_name "Catalyst AI Conversations"
        policy_scopes [{display_name: "User Only", scope_name: :only_current_user}]

        index do
          page_title "Catalyst AI Conversations"

          filter %i[title], :search, placeholder: "Search"

          sort column: "updated_at", display_name: "Updated At", default: true, default_direction: "desc"
          sort column: "created_at", display_name: "Created At"

          eager_load_associations [:user]

          column :title
          column :full_name, field_type: :association, association_name: "user",
            association_type: "belongs_to", header: "User"
          column :total_cost, field_type: :money, header: "Total Cost (USD)"
          column :created_at, field_type: :datetime
          column :updated_at, field_type: :datetime
        end

        show page_title: :title do
          tab :profile, "" do
            section "Conversation Details" do
              field :title
              field :full_name, field_type: :association, association_name: "user",
                association_type: "belongs_to", label: "User"
              field :total_cost, label: "Total Cost (USD)"
            end
            section "Log Details" do
              field :created_at, field_type: :datetime
              field :updated_at, field_type: :datetime, label: "Last Updated At"
            end
          end

          tab :messages, "ct_bot_messages", associated_model: "ct_bot_messages",
            layout_type: "ct_association_index", associated_model_name: "Catalyst::BotMessage" do
            column :id
            column :role, field_type: :badge, badge_class: Catalyst::Admin::BotMessage::ROLE_TAG_COLOR
            column :content, field_type: :custom, helper_method: :ct_bot_message_content
            column :status, field_type: :badge, badge_class: Catalyst::Admin::BotMessage::STATUS_TAG_COLOR
            column :read, field_type: :boolean
            column :total_cost, field_type: :money, header: "Total Cost"
            column :created_at, field_type: :datetime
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
