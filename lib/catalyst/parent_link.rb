module Catalyst
  # The "New" button of a record's tab opens the child's form with the parent in the query string, and the form posts
  # the parent's key as a hidden input that no form_field declares. This finds which keys such a form may set.
  class ParentLink
    def initialize(ct_model, params)
      @ct_model = ct_model
      @params = params
    end

    # The submitted attributes that point to the parent, when the user can see it and it has a tab for this model.
    def permitted_keys(raw)
      return [] unless tab && visible?

      expected_values.filter_map { |key, values| key if values.include?(raw[key].to_s) }
    end

    def record
      return @record if defined?(@record)

      id = @params["associated_id"]
      @record = (parent_model.ar_model.find_by(id:) if parent_model && id.is_a?(String))
    end

    private

    def parent_model
      name = @params["associated_class"]
      @parent_model ||= (Catalyst::Model.find_by(name: name.classify) if name.is_a?(String))
    end

    def tab
      @tab ||= parent_model&.available_actions&.find do |action|
        next if action.child_records.blank?

        reflection = reflection_for(action)
        reflection ? child_class?(reflection.klass) : action.associated_model_name.to_s == @ct_model.name
      end
    end

    def reflection_for(action) = parent_model.ar_model.reflect_on_association(action.child_records)

    def child_class?(klass) = @ct_model.ar_model <= klass || klass <= @ct_model.ar_model

    def visible?
      record.present? && %i[show index].any? do |action_name|
        next unless Catalyst::Authorization.allowed?(parent_model.name, record, action_name, missing: :allow)

        # Models with override_policy can have no scope class for the action.
        Catalyst::Authorization.scope_class(parent_model.name, action_name).nil? ||
          Catalyst::Authorization.policy_scope(parent_model.name, action_name).exists?(record.id)
      end
    end

    def expected_values
      ids = [record.id.to_s]
      reflection = reflection_for(tab)
      return {"#{@params["associated_class"]}_id" => ids} unless reflection
      return {reflection.foreign_key.to_s => ids} unless reflection.type

      {reflection.foreign_key.to_s => ids, reflection.type.to_s => [record.class.name, record.class.polymorphic_name].uniq}
    end
  end
end
