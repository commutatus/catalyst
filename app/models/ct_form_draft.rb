class CtFormDraft < ApplicationRecord
  # DB-backed state store for cm-admin progressive forms. One draft per owner:
  # opening a progressive form replaces the owner's previous draft, and a
  # refresh (fresh render) clears it. The draft carries the wizard's values
  # and staged uploads until the final submit, then it is destroyed.
  #
  # Keyed by a unique form_id generated when the form renders; step
  # submissions reference the draft through that id (hidden field), so
  # concurrent forms never collide.
  belongs_to :owner, polymorphic: true
  has_many_attached :files, dependent: :destroy

  validates :form_id, presence: true, uniqueness: true

  before_destroy :purge_staged_files

  scope :for_owner, ->(owner) { where(owner: owner) }

  def data_hash
    data || {}
  end

  # Field name → staged blob id(s), e.g. { "image" => 12, "documents" => [13, 14] }.
  def staged_attachments
    attachments || {}
  end

  # Uploaded files can't be JSON-serialized, so they are uploaded to
  # ActiveStorage and staged on this draft keyed by field name. The staged
  # blobs survive the step round trip and are transferred to the record on the
  # final submit. Callers are responsible for saving the draft afterwards.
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

  # Attaches the staged blobs to a form record so the views preview them and
  # the final save persists them. Uses the ActiveStorage setters, so changes
  # are deferred until the record is saved — hydration never writes to the DB.
  def restore_attachments(record)
    staged_attachments.each do |field, blob_ids|
      next unless record.respond_to?(field)

      blobs = Array(blob_ids).map { |id| ActiveStorage::Blob.find_by(id: id) }.compact
      next if blobs.empty?

      attachable = record.public_send(field)
      if attachable.is_a?(ActiveStorage::Attached::Many)
        existing_blobs = attachable.blobs
        new_blobs = blobs.reject { |blob| existing_blobs.map(&:id).include?(blob.id) }
        record.public_send("#{field}=", existing_blobs + new_blobs) if new_blobs.any?
      else
        record.public_send("#{field}=", blobs.first)
      end
    end
    record
  end

  # Removes the staged files and the draft (discard / cancel flow). The
  # before_destroy callback does the purging, so this just delegates.
  def purge_and_destroy
    destroy
  end

  private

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
      # Blob#purge silently no-ops while attachment rows reference the blob
      # (ActiveStorage::Blob has no dependent on its attachments), so detach
      # them from this draft first.
      files_attachments.where(blob_id: id).destroy_all
      ActiveStorage::Blob.find_by(id: id)&.purge
    end
  end
end
