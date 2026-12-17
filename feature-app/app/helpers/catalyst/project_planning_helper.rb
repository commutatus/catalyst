module Catalyst
  module ProjectPlanningHelper
    def project_status_options(_record = nil, _field = nil)
      ::Project.statuses.keys.map { |status| [status.humanize, status] }
    end

    def task_status_options(_record = nil, _field = nil)
      ::Task.statuses.keys.map { |status| [status.humanize, status] }
    end

    def ct_custom_string_field(form_obj, ct_field, value, additional_class)
      return super unless planning_record?(form_obj.object)

      ct_string_field(form_obj, ct_field, value, additional_class)
    end

    def ct_custom_single_select_field(form_obj, ct_field, value, additional_class)
      return super unless planning_record?(form_obj.object)

      ct_single_select_field(form_obj, ct_field, value, additional_class)
    end

    def ct_custom_date_field(form_obj, ct_field, value, additional_class)
      return super unless planning_record?(form_obj.object)

      ct_date_field(form_obj, ct_field, value, additional_class)
    end

    private

    def planning_record?(record)
      record.is_a?(::Project) || record.is_a?(::Task)
    end
  end
end
