class FileExport < ApplicationRecord
  include CmAdmin::CustomHelper
  include Exportable
  include CmAdmin::FileExport

  enum :status, %i[queued in_progress success failed]
  enum :export_type, %i[default_export custom_export]

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  before_save :set_completed_at
  after_create :generate_export_file

  scope :only_current_user, -> { where(exported_by_id: ::Current.user&.id) }

  def exported_by_name
    return unless exported_by

    exported_by.respond_to?(:full_name) ? exported_by.full_name : exported_by.first_name
  end

  def table_name
    associated_model_name.titleize
  end

  def export_file_link
    download_link_for_attachment(self)
  end

  private

  def set_completed_at
    return unless success? || failed?

    self.completed_at = Time.current
  end

  def generate_export_file
    return if custom_export?

    GenerateExportFileJob.perform_later(self)
  end
end
