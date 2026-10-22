class CtBotMessage < ApplicationRecord
  enum :role, { user: 0, assistant: 1 }
  enum :status, { pending: 0, success: 1, failed: 2 }

  include CmAdmin::CtBotMessage

  has_paper_trail

  has_rich_text :content
  has_many_attached :files

  MAX_FILE_SIZE = 10.megabytes

  belongs_to :ct_bot_conversation, touch: true
  has_many :ct_bot_artifacts, -> { order(:id) }, dependent: :destroy, inverse_of: :ct_bot_message
  has_many :cost_trackings, -> { order(:id) }, class_name: 'CtCostTracking', as: :trackable,
                                               dependent: :destroy, inverse_of: :trackable
  validates :content, presence: true, unless: -> { (assistant? && pending?) || files.attached? }
  validate :files_within_size_limit

  scope :unread, -> { where(read: false) }

  after_create_commit :request_reply, if: :user?

  def unread?
    !read
  end

  def broadcast
    html = CmAdmin::CtBotConversationsController.render(partial: 'cm_admin/chat_widget/ct_bot_message',
                                                        locals: { message: self })
    ActionCable.server.broadcast(CmAdmin::CtBotChannel.broadcasting_for_conversation(ct_bot_conversation_id),
                                 { id: ActionView::RecordIdentifier.dom_id(self), html: })
  end

  private

  def files_within_size_limit
    return if files.none? { |file| file.blob.byte_size > MAX_FILE_SIZE }

    errors.add(:files, "must be smaller than #{MAX_FILE_SIZE / 1.megabyte}MB each")
  end

  def request_reply
    ct_bot_conversation.ct_bot_artifacts.where(closed_at: nil).update_all(closed_at: Time.current)
    ct_bot_conversation.ct_bot_messages.assistant.pending
                       .where(created_at: CtBotReplyJob::WAIT_PERIOD.ago..).destroy_all
    reply = ct_bot_conversation.ct_bot_messages.create!(role: :assistant, status: :pending, content: '')
    CtBotReplyJob.schedule(reply)
  end
end
