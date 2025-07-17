class FileExport < ApplicationRecord
  include CmAdmin::CustomHelper
  include Exportable

  enum :status, { in_progress: 0, success: 1, failed: 2 }
  enum :export_type, { default_export: 0, custom_export: 1 }

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  after_create :generate_export_file

  private

  def generate_export_file
    return if custom_export?

    GenerateExportFileJob.perform_later(self)
  end
end
