class Catalyst::FormDraft < ApplicationRecord
  self.table_name = "ct_form_drafts"
  attribute :ar_model_name, Catalyst::Upgrade::LegacyNames::Type.new

  belongs_to :owner, polymorphic: true
  has_many_attached :files, dependent: :destroy

  validates :form_id, presence: true, uniqueness: true

  before_create :set_expiry_at
  before_destroy :purge_staged_files

  scope :for_owner, ->(owner) { where(owner:) }

  def data_hash
    data || {}
  end

  def staged_attachments
    attachments || {}
  end

  def stage_files!(field_files)
    field_files.each do |field, value|
      uploaded = Array(value).select { |item| item.is_a?(ActionDispatch::Http::UploadedFile) }
      next if uploaded.empty?

      blobs = uploaded.map { |file| stage_file(file) }.compact
      next if blobs.empty?

      purge_staged_blobs!(staged_attachments[field.to_s]) if staged_attachments[field.to_s].present?
      staged_attachments[field.to_s] = value.is_a?(Array) ? blobs.map(&:id) : blobs.first.id
    end
  end

  def restore_attachments(record)
    staged_attachments.each do |field, blob_ids|
      next unless record.respond_to?(field)

      blobs = Array(blob_ids).map { |id| ActiveStorage::Blob.find_by(id:) }.compact
      next if blobs.empty?

      attachable = record.public_send(field)
      if attachable.is_a?(ActiveStorage::Attached::Many)
        existing_blobs = attachable.blobs
        new_blobs = blobs.reject { |blob| existing_blobs.map(&:id).include?(blob.id) }
        record.public_send(:"#{field}=", existing_blobs + new_blobs) if new_blobs.any?
      else
        record.public_send(:"#{field}=", blobs.first)
      end
    end
    record
  end

  private

  def set_expiry_at
    self.expiry_at ||= 30.days.from_now
  end

  def purge_staged_files
    purge_staged_blobs!(staged_attachments.values.flatten.compact.uniq)
  end

  def stage_file(file)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file,
      filename: file.original_filename,
      content_type: file.content_type
    )
    files.attach(blob)
    blob
  end

  def purge_staged_blobs!(blob_ids)
    Array(blob_ids).compact.uniq.each do |id|
      files_attachments.where(blob_id: id).destroy_all
      ActiveStorage::Blob.find_by(id:)&.purge
    end
  end
end
