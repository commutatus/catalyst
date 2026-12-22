class Catalyst::RubyLlmUsage < RubyLLM::ActiveRecord::Usage
  self.table_name = "ruby_llm_usages"

  include Catalyst::Admin::RubyLlmUsage

  scope :for_user, lambda { |user|
    next none if user.nil?

    where(owner: user)
      .or(where(chat_type: "Catalyst::BotConversation", chat_id: Catalyst::BotConversation.where(user:).select(:id)))
      .or(where(owner_type: "Catalyst::BotTranscription", owner_id: Catalyst::BotTranscription.where(user:).select(:id)))
  }
  scope :only_current_user, -> { for_user(Current.user) }

  has_one_attached :request_payload

  after_commit :refresh_parent_total_cost, on: %i[create update]

  def request_payload_json
    return unless request_payload.attached?

    @request_payload_json ||= JSON.parse(request_payload.download).with_indifferent_access
  end

  private

  def refresh_parent_total_cost
    [owner, message, chat].compact.uniq.each do |record|
      record.refresh_total_cost! if record.respond_to?(:refresh_total_cost!)
    end
  end
end
