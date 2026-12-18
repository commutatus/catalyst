class Catalyst::FileImport < ApplicationRecord
  self.table_name = "ct_file_imports"
  attribute :associated_model_name, Catalyst::Upgrade::LegacyNames::Type.new

  include Catalyst::Admin::FileImport

  belongs_to :added_by, polymorphic: true

  enum :status, {in_progress: 0, success: 1, failed: 2, queued: 3, partial_success: 4}
  enum :import_type, ::Catalyst::Models::Importer::VALID_IMPORTER_TYPES

  has_one_attached :import_file

  # Only on create, so lowering a limit doesn't stop the job from updating earlier imports.
  validate :import_file_within_limits, on: :create

  after_create_commit :process_uploaded_file

  store_accessor :error_report, :invalid_row_items

  scope :only_current_user, -> { where(added_by_id: Current.user&.id) }

  def process_uploaded_file
    FileImportProcessorJob.perform_later(self)
  end

  def imported_file_name
    import_file.filename.to_s
  end

  def display_title
    "[#{id}] #{imported_file_name}"
  end

  def display_name
    ::Catalyst::Model.find_by(name: associated_model_name)&.display_name
  end

  def added_by_name
    added_by.first_name
  end

  def import_link
    be_url = Rails.application.credentials[:be_url]
    import_path = Catalyst::Engine.routes.url_helpers.ct_show_ct_file_import_path(id)
    "#{be_url}#{import_path}"
  end

  def import_email_subject
    module_name = associated_model_name.titleize
    case status.to_s
    when "success"
      "#{module_name} import completed successfully"
    when "partial_success"
      "#{module_name} import completed with errors"
    when "failed"
      "#{module_name} import failed"
    end
  end

  def import_email_partial_path
    {
      "success" => "catalyst/mailers/file_import/success",
      "partial_success" => "catalyst/mailers/file_import/partial_success",
      "failed" => "catalyst/mailers/file_import/failed"
    }[status.to_s]
  end

  private

  def import_file_within_limits
    return unless import_file.attached?

    extensions = Catalyst::ImportLimits[:allowed_extensions]
    if extensions&.exclude?(import_file.filename.extension.downcase)
      errors.add(:import_file, "must be one of these types: #{extensions.join(", ")}")
    end

    max_size = Catalyst::ImportLimits[:max_file_size]
    return unless max_size && import_file.byte_size > max_size

    errors.add(:import_file, "is too large (maximum is #{ActiveSupport::NumberHelper.number_to_human_size(max_size)})")
  end
end
