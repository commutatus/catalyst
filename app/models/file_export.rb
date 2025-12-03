class FileExport < ApplicationRecord
  enum :status, %i[queued in_progress success failed]
  enum :export_type, %i[default_export custom_export]

  include CmAdmin::CustomHelper
  include Exportable
  include CmAdmin::FileExport

  store_accessor :error_report, :error_message

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  before_save :set_completed_at
  after_create :generate_export_file

  scope :only_current_user, -> { where(exported_by_id: ::Current.user&.id) }

  delegate :url, to: :export_file, prefix: true, allow_nil: true

  def exported_by_name
    return unless exported_by

    exported_by.respond_to?(:full_name) ? exported_by.full_name : exported_by.first_name
  end

  def table_name
    associated_model_name.titleize
  end

  def display_name
    ::CmAdmin::Model.find_by(name: associated_model_name)&.display_name
  end

  def mark_failed(error_message)
    self.error_message = error_message
    self.status = :failed
    save!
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
