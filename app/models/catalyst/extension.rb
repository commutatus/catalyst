# An action or dashboard added to a Catalyst model from data instead of the DSL, usually by cmaibot. The kind
# (Catalyst::Extensions.kinds) validates the settings and builds the screen objects on each request; nothing is
# evaluated from the stored data, which holds only names, labels and choices from fixed lists.
class Catalyst::Extension < ApplicationRecord
  self.table_name = "ct_extensions"

  STATUS_BADGE_CLASS = {active: "ct-badge-green", disabled: "ct-badge-gray"}.freeze

  include Catalyst::Admin::Extension
  include Trackable

  MAX_SETTINGS_BYTES = 16.kilobytes
  ICON_FORMAT = /\Afa[a-z0-9 -]{0,60}\z/

  # Built pieces of one extension: the action and, for forms and dashboards, its sections.
  Built = Struct.new(:action, :fields)

  enum :status, {active: 0, disabled: 1}, validate: true

  scope :ordered, -> { order(:position, :id) }

  validates :kind, :target_model, :key, :label, presence: true
  validates :key, format: {with: Catalyst::Extensions::KEY_FORMAT, message: "must be lowercase letters, digits and underscores"},
    uniqueness: {scope: :target_model}
  validates :label, length: {maximum: 60}
  validate :kind_is_registered
  validate :target_is_a_catalyst_model
  validate :key_is_free
  validate :settings_parse
  validate :settings_are_valid
  validate :target_permission, on: :create

  before_create :assign_position

  # Deleting an extension removes it from another model's screens, so the user also needs the kind's permission on that
  # model (edit for forms, index for dashboards), whether they delete from the admin screen or through cmaibot. Runs
  # before the delete so a refusal leaves the row untouched and reaches the caller as an error, not an exception.
  before_destroy :ensure_target_permission

  def ct_model = Catalyst::Model.find_by(name: target_model)

  def kind_class = Catalyst::Extensions.kind(kind)

  def action_name = Catalyst::Extensions.action_name(key)

  # The permission a user needs on the target model to use, create or delete this extension.
  def permission_name = kind_class&.permission_name

  def settings
    value = super
    value.is_a?(Hash) ? value.with_indifferent_access : {}.with_indifferent_access
  end

  # Forms and the generic MCP create tool send settings as JSON text.
  def settings=(value)
    @settings_parse_error = nil
    if value.is_a?(String)
      value = value.strip.empty? ? {} : JSON.parse(value)
      @settings_parse_error = "must be a JSON object" unless value.is_a?(Hash)
      value = {} if @settings_parse_error
    end
    super
  rescue JSON::ParserError => e
    @settings_parse_error = "is not valid JSON (#{e.message.truncate(80)})"
    super({})
  end

  # Rows are checked again on every use, so a field later removed from the edit form, or a filter removed from the
  # index, drops the extension instead of exposing it. Failures are reported, never raised, so one bad row cannot break
  # the screen it is attached to.
  def build_for(ct_model)
    kind_object = kind_class&.new(self, ct_model)
    return if kind_object.nil? || kind_object.errors.any?

    kind_object.build
  rescue => e
    Catalyst.report_error(e, extension_id: id, kind:, target_model:)
    nil
  end

  private

  def kind_is_registered
    errors.add(:kind, "must be one of #{Catalyst::Extensions.kinds.keys.to_sentence}") if kind.present? && kind_class.nil?
  end

  def target_is_a_catalyst_model
    errors.add(:target_model, "is not a Catalyst model") if target_model.present? && ct_model.nil?
  end

  # An extension's routes sit next to the model's own member routes (":id/<name>"), so a key equal to a code-defined
  # action or path segment would make that action unreachable through the extension URL.
  def key_is_free
    return if ct_model.nil? || key.blank?

    taken = ct_model.defined_actions.flat_map { |action| [action.name, action.path.to_s.split("/").last] }.compact
    errors.add(:key, "is already used by an action on #{target_model}") if taken.include?(key) || key == Catalyst::Extensions::ROUTE_SEGMENT
  end

  # No user (console, jobs) means a system delete; an extension whose model is gone can always be cleaned up.
  def ensure_target_permission
    return if ::Current.user.nil? || ct_model.nil? || permission_name.blank?
    return if Catalyst::Authorization.allowed?(target_model, ct_model.ar_model, permission_name)

    errors.add(:base, "You need the #{permission_name.humanize.downcase} permission on #{target_model} to delete this extension")
    throw :abort
  end

  def settings_parse
    errors.add(:settings, @settings_parse_error) if @settings_parse_error
  end

  # Adding an extension changes another model's screens, so the user needs the kind's permission there too (edit for
  # forms, index for dashboards). No user means a console or job.
  def target_permission
    return if ::Current.user.nil? || ct_model.nil? || permission_name.blank?
    return if Catalyst::Authorization.allowed?(target_model, ct_model.ar_model, permission_name)

    errors.add(:base, "You need the #{permission_name.humanize.downcase} permission on #{target_model} to add this extension")
  end

  def assign_position
    self.position = self.class.where(target_model:).maximum(:position).to_i + 1 if position.to_i.zero?
  end

  def settings_are_valid
    return errors.add(:settings, "must be at most #{MAX_SETTINGS_BYTES} bytes") if settings.to_json.bytesize > MAX_SETTINGS_BYTES
    return if @settings_parse_error
    return if kind_class.nil? || ct_model.nil?

    kind_class.new(self, ct_model).errors.each { |message| errors.add(:settings, message) }
  end
end
