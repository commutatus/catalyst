module Catalyst
  class WorkflowEventPublisher
    MAX_PAYLOAD_BYTES = 16_384
    UNSUPPORTED_VALUE = Object.new.freeze

    def initialize(model:, record_id:, event_type:, changes:, actor: nil, config: Catalyst.config)
      @model = model
      @record_id = record_id
      @event_type = event_type.to_s
      @changes = changes
      @actor = actor
      @config = config
    end

    def call
      errors = []
      errors << "invalid workflow event type" unless WorkflowEvent::EVENT_TYPES.include?(@event_type)
      errors << "record_id must be present" if @record_id.blank?
      errors << "changes must be a hash" unless @changes.is_a?(Hash)
      return result(false, errors) if errors.any?
      return result(true) unless @config.workflow_automation_enabled

      unless @model.is_a?(Class) && @model < ActiveRecord::Base
        return result(false, ["model must be an ActiveRecord model class"])
      end

      model_name = @model.base_class.name
      return result(true) if model_name.blank? || model_name.start_with?("Catalyst::")

      encrypted_fields = Array(@model.encrypted_attributes)
      safe_changes = {}
      @changes.each do |field, pair|
        field = field.to_s
        next unless @config.workflow_event_fields.fetch(model_name, []).include?(field)
        next if encrypted_fields.include?(field)
        unless pair.is_a?(Array) && pair.length == 2
          return result(false, ["changes for #{field} must be a two-value array"])
        end

        values = pair.map { |value| scalar(value) }
        safe_changes[field] = values unless values.include?(UNSUPPORTED_VALUE)
      end
      return result(true) if safe_changes.empty?
      if safe_changes.to_json.bytesize > MAX_PAYLOAD_BYTES
        return result(false, ["workflow event payload exceeds #{MAX_PAYLOAD_BYTES} bytes"])
      end

      actor = @actor || (::Current.user if defined?(::Current) && ::Current.respond_to?(:user))
      event = WorkflowEvent.create!(
        event_type: @event_type,
        record_type: model_name,
        record_id: @record_id.to_s,
        field_changes: safe_changes,
        actor_type: actor&.class&.name,
        actor_id: actor&.id&.to_s
      )
      result(true, [], event)
    end

    private

    def scalar(value)
      return value if value.nil? || value.is_a?(String) || value.is_a?(Integer) || value.is_a?(BigDecimal) || value == true || value == false
      return value if value.is_a?(Float) && value.finite?
      return value.iso8601 if value.is_a?(Date) || value.is_a?(Time) || value.is_a?(ActiveSupport::TimeWithZone)

      UNSUPPORTED_VALUE
    end

    def result(success, errors = [], event = nil)
      {success:, errors:, event:}
    end
  end
end
