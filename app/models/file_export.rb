class FileExport < ApplicationRecord
  include CmAdmin::CustomHelper
  include Exportable

  enum :status, { in_progress: 0, success: 1, failed: 2 }
  enum :export_type, { default_export: 0, custom_export: 1 }

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  after_create :generate_export_file
  after_save :send_error_report, if: :failed?

  def cm_model_name
    CmAdmin::Model.find_by(name: associated_model_name)&.display_name
  end

  private

  def generate_export_file
    return if custom_export?

    GenerateExportFileJob.perform_later(self)
  end

  def send_error_report
    SendCmAdminEmailJob.perform_later(
      to: exported_by.email,
      subject: "#{cm_model_name} Export Failed - Please Try Again",
      body: <<~HTML
        <h3>#{cm_model_name} Export Failed</h3>
        <p>We encountered an error while processing your export request for <strong>#{cm_model_name}</strong>. Unfortunately, the operation could not be completed successfully.</p>
        <p>Try again in a few minutes. If it still doesn’t work, feel free to contact the system admin for help.</p>
      HTML
    )
  end
end
