class FileExport < ApplicationRecord
  include CmAdmin::CustomHelper
  include Exportable

  enum :status, { in_progress: 0, success: 1, failed: 2 }

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  after_create :generate_export_file

  private

  def generate_export_file
    GenerateExportFileJob.perform_later(self)
  end
end
