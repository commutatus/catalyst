module Catalyst
  module WorkflowEventCapture
    extend ActiveSupport::Concern

    included do
      before_destroy :capture_workflow_event_destroy_values
      after_create :record_workflow_event_created
      after_update :record_workflow_event_updated
      after_destroy :record_workflow_event_destroyed
    end

    private

    def capture_workflow_event_destroy_values
      fields = workflow_event_capture_fields
      @workflow_event_destroy_values = fields.index_with { |field| [public_send(field), nil] }
    end

    def record_workflow_event_created
      fields = workflow_event_capture_fields
      values = fields.index_with { |field| [nil, public_send(field)] }
      create_workflow_event("record.created", values)
    end

    def record_workflow_event_updated
      fields = workflow_event_capture_fields
      create_workflow_event("record.updated", saved_changes.slice(*fields))
    end

    def record_workflow_event_destroyed
      create_workflow_event("record.destroyed", @workflow_event_destroy_values || {})
    end

    def create_workflow_event(event_type, values)
      result = Catalyst::WorkflowEventPublisher.new(
        model: self.class.base_class,
        record_id: id,
        event_type:,
        changes: values
      ).call
      raise ArgumentError, result[:errors].join(", ") unless result[:success]
    end

    def workflow_event_capture_fields
      return [] unless Catalyst.config.workflow_automation_enabled

      model_name = self.class.base_class.name
      return [] if model_name.blank? || model_name.start_with?("Catalyst::")

      Catalyst.config.workflow_event_fields.fetch(model_name, []).select do |field|
        has_attribute?(field)
      end
    end
  end
end
