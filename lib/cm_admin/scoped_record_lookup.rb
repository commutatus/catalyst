module CmAdmin
  module ScopedRecordLookup
    module_function

    def records_source(ar_model, model_name, action_name, scope_class = nil)
      scope_class ||= "CmAdmin::#{model_name}Policy#{action_name.to_s.classify}Scope".safe_constantize
      scope_class ? scope_class.new(Current.user, ar_model).resolve : ar_model
    end

    def fetch_ar_object(records_source, id)
      return records_source.friendly.find(id) if records_source.respond_to?(:friendly)

      if id.to_s.match?(/\A[A-Z]+-\d+\z/) && records_source.column_names.include?("formatted_id")
        return records_source.find_by!(formatted_id: id)
      end

      records_source.find(id)
    end
  end
end
