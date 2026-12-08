class Catalyst::MessageAttachment < ApplicationRecord
  self.table_name = "ct_message_attachments"
  enum :media_type, {image: 0, video: 1, audio: 2, document: 3}
  enum :disposition, {inline: 0, attachment: 1}

  belongs_to :message, class_name: "Catalyst::Message", inverse_of: :ct_message_attachments
  has_one_attached :attachment

  def self.media_type_for(content_type)
    case content_type.to_s
    when %r{^image/} then :image
    when %r{^video/} then :video
    when %r{^audio/} then :audio
    else :document
    end
  end

  def downloaded?
    attachment.attached?
  end
end
