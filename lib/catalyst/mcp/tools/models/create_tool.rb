module Catalyst
  module Mcp
    module Tools
      module Models
        class CreateTool < Base
          action_suffix "create"

          class << self
            attr_accessor :form_input

            def available_for?(ct_model)
              ::Catalyst::Models::Action.find_by(ct_model, name: "create").present? &&
                FormInput.for_new_action(ct_model).any_input?
            end

            def configure(tool)
              tool.form_input = FormInput.for_new_action(tool.ct_model)
              tool.description tool_description(tool.ct_model)
              tool.input_schema tool.form_input.schema
              tool.annotations WRITE_ONLY_ANNOTATIONS
            end

            def perform(args, _server_context)
              ::Catalyst::Current.action_type = "default#{Mcp::AUDIT_MARKER}"
              ::Catalyst::Current.action_name = "create"

              ensure_foreign_keys_visible!(args)
              record = model.new(form_input.attributes_for(args))
              Catalyst::Authorization.authorize!(model.name, record, :create, missing: :deny)
              scope = Catalyst::Authorization.policy_scope(model.name, :create, missing: :none)
              raise ActiveRecord::RecordInvalid, record unless Catalyst::Authorization.save_within_scope(record, scope)

              RecordSerializer.show(record, ct_model)
            end

            private

            def ensure_foreign_keys_visible!(args)
              assignable = form_input.assignable_names
              model.reflect_on_all_associations(:belongs_to).each do |reflection|
                fk = reflection.foreign_key.to_s
                next if reflection.polymorphic? || args[fk].blank? || assignable.exclude?(fk)

                parent_model = ::Catalyst::Model.find_by(name: reflection.klass.name)
                raise ArgumentError, "#{reflection.klass.name} is not available to MCP tools" if parent_model.nil?

                args[fk] = visible_parent(parent_model, args[fk]).id
              end
              ensure_polymorphic_parents_visible!(args)
            end

            def ensure_polymorphic_parents_visible!(args)
              form_input.polymorphic_parents.each do |parent|
                id, type = args.values_at(parent.id_key, parent.type_key)
                next if id.blank? && type.blank?
                if id.blank? || type.blank?
                  raise ArgumentError, "#{parent.id_key} and #{parent.type_key} must be given together"
                end
                unless parent.model_names.include?(type.to_s)
                  raise ArgumentError, "#{parent.type_key} must be one of: #{parent.model_names.join(", ")}"
                end

                record = visible_parent(::Catalyst::Model.find_by(name: type.to_s), id)
                args[parent.id_key] = record.id
                args[parent.type_key] = record.class.polymorphic_name
              end
            end

            def visible_parent(parent_model, id)
              scope = Catalyst::Authorization.policy_scope(parent_model.name, :index, missing: :none)
              parent = Catalyst::Authorization.find_record(scope, id)
              Catalyst::Authorization.authorize!(parent_model.name, parent, :show, missing: :deny)
              parent
            end

            def tool_description(ct_model)
              "Create a #{ct_model.name} using the fields of its Catalyst form. " \
                "For fields with x-helper-method, call fetch_options first to get valid values. " \
                "Values outside a select field's options are rejected. " \
                "#{ct_model.name} is defined as #{ct_model.description}"
            end
          end
        end
      end
    end
  end
end
