module Attachable
  extend ActiveSupport::Concern

  DEFAULT_MAX_ATTACHMENT_SIZE = 1.gigabyte
  DATA_URI = %r{\Adata:([-\w]+/[-\w+.]+)?;base64,(.*)}m

  class_methods do
    def attachment_max_size
      defined?(super) ? super : DEFAULT_MAX_ATTACHMENT_SIZE
    end

    def attachment_content_types(_attachment_type)
      nil
    end
  end

  def save_with_attachments
    transaction do
      files = attachment_files
      save!
      attach_files(files)
    end
  end

  def update!(args)
    add_accessors_for_attachment_types
    transaction do
      assign_attributes(args)
      files = attachment_files
      save!
      attach_files(files)
    end
    true
  end

  def initialize(args)
    add_accessors_for_attachment_types
    super
  end

  def save_attachment
    attach_files(attachment_files)
  end

  def attached_url(attachment_type)
    if send(attachment_type.to_s).attached? && send(attachment_type.to_s).instance_of?(ActiveStorage::Attached::One)
      Rails.application.routes.url_helpers.rails_blob_url(send(attachment_type.to_s))
    elsif send(attachment_type.to_s).attached? && send(attachment_type.to_s).instance_of?(ActiveStorage::Attached::Many)
      send(attachment_type.to_s)
    end
  end

  private

  # Checks every upload of every attachment type before anything is saved or attached.
  def attachment_files
    self.class.attachment_types.flat_map do |attachment_type|
      uploads = [send(:"#{attachment_type}_file")].flatten.compact_blank
      uploads.map { |upload| [attachment_type, attachment_from(attachment_type, upload)] }
    end
  end

  def attach_files(files)
    files.each { |attachment_type, file| send(attachment_type).attach(**file) }
  end

  def attachment_from(attachment_type, upload)
    content_type, encoded_data = upload[:content].to_s.match(DATA_URI)&.captures
    reject_attachment!(attachment_type, "is not a valid file") unless encoded_data

    # Base64 turns 4 characters into 3 bytes: reject before decoding a payload that is clearly too large.
    estimated_size = (encoded_data.bytesize - encoded_data.last(2).count("=")) * 3 / 4
    reject_attachment!(attachment_type, "is too large") if estimated_size > self.class.attachment_max_size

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
