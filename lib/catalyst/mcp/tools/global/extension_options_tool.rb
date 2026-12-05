module Catalyst
  module Mcp
    module Tools
      module Global
        # Describes what can be added to a model as an extension. The generic tools (extension_list, extension_create,
        # extension_destroy...) handle the records themselves; this is the one thing they cannot do, as it describes
        # another model's fields, filters and associations.
        class ExtensionOptionsTool < Base
          tool_name "extension_options"
          description "What extensions (actions and dashboards added from data) can be added to a model: each kind's " \
            "settings, the edit-form fields a form or value may use, and the index filters, columns and associations a " \
            "dashboard may use. Call this before extension_create, which takes these settings as JSON text. To see existing extensions use extension_list."
          input_schema({
            type: "object",
            properties: {target_model: {type: "string", description: "Catalyst model name, e.g. User"}},
            required: ["target_model"]
          })
          annotations READ_ONLY_ANNOTATIONS

          class << self
            def visible_to?(granted) = granted.include?(["Catalyst::Extension", "create"])

            def perform(args, _server_context)
              raise ::Pundit::NotAuthorizedError unless Catalyst::Extensions.available? &&
                Catalyst::Authorization.allowed?("Catalyst::Extension", Catalyst::Extension, "create")

              ct_model = Catalyst::Model.find_by(name: args["target_model"].to_s)
              raise ArgumentError, "#{args["target_model"]} is not a Catalyst model" if ct_model.nil?

              {
                target_model: ct_model.name,
                existing_keys: Catalyst::Extension.where(target_model: ct_model.name).pluck(:key),
                kinds: kinds_for(ct_model),
                edit_form_fields: Catalyst::Extensions::FieldAllowlist.form_fields(ct_model).keys,
                index_filters: Array(ct_model.find_action(:index)&.filters).compact.map { |filter| filter_entry(filter) },
                columns: Catalyst::Extensions::FieldAllowlist.readable_columns(ct_model.ar_model).index_with { |name| ct_model.ar_model.columns_hash[name].type },
                associations: associations_for(ct_model)
              }
            end

            private

            def kinds_for(ct_model)
              Catalyst::Extensions.kinds.filter_map do |name, kind|
                next unless Catalyst::Authorization.allowed?(ct_model.name, ct_model.ar_model, kind.permission_name)

                {kind: name, summary: kind.summary, needs_permission: kind.permission_name, settings: kind.settings_help}
              end
            end

            def filter_entry(filter)
              {name: (filter.filter_type == :search) ? "search" : filter.db_column_name.to_s, type: filter.filter_type}
            end

            def associations_for(ct_model)
              ct_model.ar_model.reflect_on_all_associations.filter_map do |reflection|
                next if reflection.polymorphic? || !Catalyst::Model.find_by(name: reflection.klass.name)

                {name: reflection.name.to_s, macro: reflection.macro, model: reflection.klass.name}
              rescue NameError
                nil
              end
            end
          end
        end
      end
    end
  end
end
