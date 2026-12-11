class Catalyst::FileExport < ApplicationRecord
  self.table_name = "ct_file_exports"
  attribute :associated_model_name, Catalyst::Upgrade::LegacyNames::Type.new

  enum :status, %i[queued in_progress success failed partial_success]
  enum :export_type, %i[default_export custom_export]

  include Catalyst::CustomHelper
  include Exportable
  include Catalyst::Admin::FileExport

  store_accessor :error_report, :error_message, :processing_errors

  # Inputs for the generic create action (and so the file_export_create MCP tool); turned into `params` on create.
  attribute :filters_json, :string
  attribute :sort_column, :string
  attribute :sort_direction, :string
  attribute :cc

  has_one_attached :export_file
  belongs_to :exported_by, polymorphic: true

  before_validation :build_export_request, on: :create, if: :export_request?
  validate :associated_model_must_be_exportable, :cc_must_be_users, on: :create, if: :export_request?
  before_save :set_completed_at
  after_create :generate_export_file

  scope :only_current_user, -> { where(exported_by_id: ::Current.user&.id) }

  delegate :url, to: :export_file, prefix: true, allow_nil: true

  def exported_by_name
    return unless exported_by

    exported_by.respond_to?(:full_name) ? exported_by.full_name : exported_by.first_name
  end

  def cc_emails
    Array(params.to_h.with_indifferent_access[:cc])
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

  # The UI and role exports pass `params` themselves; only bare create requests are built here. Decided once,
  # before build_export_request fills params, so the validations that follow still run.
  def export_request?
    return @export_request if defined?(@export_request)

    @export_request = params.blank?
  end

  def export_ct_model
    @export_ct_model ||= ::Catalyst::Model.find_by(name: associated_model_name)
  end

  def build_export_request
    self.exported_by ||= ::Current.user
    self.action_name ||= "export"
    self.expires_at ||= 1.day.from_now
    return unless export_ct_model

    self.params = {
      class_name: associated_model_name,
      action_name: "index",
      filters: Catalyst::Mcp::Filters.export_filters(export_ct_model, parsed_filters),
      sort: sort_column.present? ? {sort_column => {"dir" => sort_direction.presence || "asc"}} : {},
      columns: export_ct_model.available_fields[:index].select(&:exportable).map { |column| column.field_name.to_s },
      selected_ids: nil,
      cc: Catalyst::Recipients.parse(cc).presence
    }
  end

  def cc_must_be_users
    unknown = Catalyst::Recipients.unknown(Catalyst::Recipients.parse(cc))
    errors.add(:cc, "must be email addresses of existing users (unknown: #{unknown.join(", ")})") if unknown.any?
  end

  def parsed_filters
    filters_json.present? ? JSON.parse(filters_json) : {}
  rescue JSON::ParserError
    errors.add(:filters_json, "must be valid JSON")
    {}
  end

  def associated_model_must_be_exportable
    if export_ct_model.nil?
      errors.add(:associated_model_name, "is not a registered Catalyst model")
    elsif ::Catalyst::Models::Action.find_by(export_ct_model, name: "export").blank? ||
        !::Catalyst::Authorization.allowed?(associated_model_name, associated_model_name.constantize, :export)
      errors.add(:associated_model_name, "cannot be exported by you")
    end
  end

  def set_completed_at
    return unless %w[success failed partial_success].include?(status.to_s)

    self.completed_at = Time.current
  end

  def generate_export_file
    return if custom_export?

    GenerateExportFileJob.perform_later(self)
  end
end
