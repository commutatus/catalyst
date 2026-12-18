module Attachable
  extend ActiveSupport::Concern

  MAX_ATTACHMENT_SIZE = 1.gigabyte
  DATA_URI = %r{\Adata:([-\w]+/[-\w+.]+)?;base64,(.*)}m

  class_methods do
    # Defined in a parent class such as ApplicationRecord, it sets the limit for every model.
    def attachment_max_size
      defined?(super) ? super : MAX_ATTACHMENT_SIZE
    end

    def attachment_content_types(_attachment_type)
      nil
    end
  end

  def save_with_attachments
    save!
    save_attachment
  end

  def update!(args)
    add_accessors_for_attachment_types
    super
    save_attachment
  end

  def initialize(args)
    add_accessors_for_attachment_types
    super
  end

  def save_attachment
    self.class.attachment_types.each do |attachment_type|
      uploads = [send(:"#{attachment_type}_file")].flatten.compact_blank
      files = uploads.map { |upload| attachment_from(attachment_type, upload) }
      files.each { |file| send(attachment_type).attach(**file) }
    end
  end

  def attached_url(attachment_type)
    if send(attachment_type.to_s).attached? && send(attachment_type.to_s).instance_of?(ActiveStorage::Attached::One)
      Rails.application.routes.url_helpers.rails_blob_url(send(attachment_type.to_s))
    elsif send(attachment_type.to_s).attached? && send(attachment_type.to_s).instance_of?(ActiveStorage::Attached::Many)
      send(attachment_type.to_s)
    end
  end

  private

  def attachment_from(attachment_type, upload)
    content_type, encoded_data = upload[:content].to_s.match(DATA_URI)&.captures
    reject_attachment!(attachment_type, "is not a valid file") unless encoded_data

    data = Base64.decode64(encoded_data)
    reject_attachment!(attachment_type, "is too large") if data.bytesize > self.class.attachment_max_size

    filename = File.basename(upload[:filename].to_s)
    allowed_types = self.class.attachment_content_types(attachment_type)
    if allowed_types&.exclude?(Marcel::MimeType.for(StringIO.new(data), name: filename, declared_type: content_type))
      reject_attachment!(attachment_type, "has a file type that is not allowed")
    end

    {io: StringIO.new(data), filename: filename, content_type: content_type}
  end

  def reject_attachment!(attachment_type, message)
    errors.add(attachment_type, message)
    raise ActiveRecord::RecordInvalid, self
  end

  def add_accessors_for_attachment_types
    self.class.attachment_types.each do |attachment_type|
      singleton_class.class_eval { attr_accessor :"#{attachment_type}_file" }
    end
  end
end
