class Catalyst::FileExport < ApplicationRecord
  self.table_name = "ct_file_exports"
  attribute :associated_model_name, Catalyst::Upgrade::LegacyNames::Type.new

  enum :status, %i[queued in_progress success failed partial_success]
  enum :export_type, %i[default_export custom_export]

  include Catalyst::CustomHelper
  include Exportable
  include Catalyst::Admin::FileExport

  store_accessor :error_report, :error_message, :processing_errors

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  before_save :set_completed_at
  after_create :generate_export_file

  scope :only_current_user, -> { where(exported_by_id: ::Current.user&.id) }

  # The page the export came from, shown as a link. Rows created before exports were validated, or by host code, may hold
  # any value, so only a same-origin path is linked.
  def request_path
    url if url.present? && Catalyst::ExportRequest.safe_path?(url)
  end

  def expired?
    expires_at.present? && expires_at.past?
  end

  # No download link once the export has expired.
  def export_file_url(...)
    export_file&.url(...) unless expired?
  end

  def exported_by_name
    return unless exported_by

    exported_by.respond_to?(:full_name) ? exported_by.full_name : exported_by.first_name
  end

  def table_name
    associated_model_name.titleize
  end

  def display_name
    ::Catalyst::Model.find_by(name: associated_model_name)&.display_name
  end

  def mark_failed(error_message)
    self.error_message = error_message
    self.status = :failed
    save!
  end

  def mark_partial_success
    error_message = <<~MSG.squish
      Export completed with partial success.
      One or more records encountered processing errors during export.
      As a result, data integrity cannot be guaranteed.
      Affected cells are marked with “ERR: Contact Support.”
      Please review the exported file carefully and contact Support if you need assistance.
      For complete and reliable data, rerun the export after the underlying issue has been resolved.
    MSG
    self.error_message = error_message
    self.status = :partial_success
    save!
  end

  private

  def set_completed_at
    return unless %w[success failed partial_success].include?(status.to_s)

    self.completed_at = Time.current
  end

  def generate_export_file
    return if custom_export?

    GenerateExportFileJob.perform_later(self)
  end
end
