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

  monetize :total_cost_cents, allow_nil: true

  validates :content, presence: true, unless: -> { (assistant? && pending?) || files.attached? }
  validate :files_within_size_limit

  scope :unread, -> { where(read: false) }
  scope :only_current_user, -> { where(ct_bot_conversation: CtBotConversation.only_current_user) }

  before_save :set_completed_at, if: -> { !pending? && completed_at.nil? }
  after_create_commit :request_reply, if: :user?
  after_destroy_commit :refresh_conversation_total_cost

  def unread?
    !read
  end

  def broadcast
    html = CmAdmin::CtBotConversationsController.render(partial: 'cm_admin/chat_widget/ct_bot_message',
                                                        locals: { message: self })
    ActionCable.server.broadcast(CmAdmin::CtBotChannel.broadcasting_for_conversation(ct_bot_conversation_id),
                                 { id: ActionView::RecordIdentifier.dom_id(self), html: })
  end

  def refresh_total_cost!
    update_column(:total_cost_cents, cost_trackings.sum(:total_cost_cents))
    refresh_conversation_total_cost
  end

  private

  def set_completed_at
    self.completed_at = Time.current
  end

  def refresh_conversation_total_cost
    ct_bot_conversation.refresh_total_cost! unless ct_bot_conversation.destroyed?
  end

  def files_within_size_limit
    return if files.none? { |file| file.blob.byte_size > MAX_FILE_SIZE }

    errors.add(:files, "must be smaller than #{MAX_FILE_SIZE / 1.megabyte}MB each")
  end

  def request_reply
    ct_bot_conversation.ct_bot_artifacts.where(closed_at: nil).update_all(closed_at: Time.current)
    reply = ct_bot_conversation.ct_bot_messages.create!(role: :assistant, status: :pending, content: '')
    CtBotReplyJob.perform_later(reply.id)
  end
end
