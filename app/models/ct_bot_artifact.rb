class CtBotArtifact < ApplicationRecord
  enum :kind, { question: 0 }

  belongs_to :ct_bot_message, inverse_of: :ct_bot_artifacts

  store_accessor :payload, :options, :multi_select

  validate :question_present, if: :question?

  def to_partial_path
    "cm_admin/chat_widget/artifacts/#{kind}"
  end

  def open?
    closed_at.nil?
  end

  def answer!(labels)
    labels = Array(labels).compact_blank.uniq
    return false if labels.empty? || (labels - Array(options).pluck('label')).any? || (labels.many? && !multi_select)

    with_lock do
      next false unless open?

      update!(response: { selected: labels }, closed_at: Time.current)
      ct_bot_message.ct_bot_conversation.ct_bot_messages
                    .create!(role: :user, status: :success, content: ERB::Util.html_escape(labels.join(', ')))
      true
    end
  end

  private

  def question_present
    errors.add(:payload, 'must include a question') if payload['question'].blank?
  end
end
