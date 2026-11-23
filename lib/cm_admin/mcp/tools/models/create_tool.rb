module CmAdmin
  module Mcp
    module Tools
      module Models
        class CreateTool < Base
          action_suffix "create"

          class << self
            attr_accessor :form_input

            def available_for?(cm_model)
              ::CmAdmin::Models::Action.find_by(cm_model, name: "create").present? &&
                FormInput.for_new_action(cm_model).any_input?
            end

            def configure(tool)
              tool.form_input = FormInput.for_new_action(tool.cm_model)
              tool.description tool_description(tool.cm_model)
              tool.input_schema tool.form_input.schema
              tool.annotations WRITE_ONLY_ANNOTATIONS
            end

            def perform(args, _server_context)
              ::CmCurrent.action_type = "default#{Mcp::AUDIT_MARKER}"
              ::CmCurrent.action_name = "create"

              ensure_foreign_keys_visible!(args)
              record = model.new(form_input.attributes_for(args))
              CmAdmin::Authorization.authorize!(model.name, record, :create, missing: :deny)
              scope = CmAdmin::Authorization.policy_scope(model.name, :create, missing: :none)
              raise ActiveRecord::RecordInvalid, record unless CmAdmin::Authorization.save_within_scope(record, scope)

              RecordSerializer.show(record, cm_model)
            end

            private

            def ensure_foreign_keys_visible!(args)
              assignable = form_input.assignable_names
              model.reflect_on_all_associations(:belongs_to).each do |reflection|
                fk = reflection.foreign_key.to_s
                next if reflection.polymorphic? || args[fk].blank? || assignable.exclude?(fk)

                parent_model = ::CmAdmin::Model.find_by(name: reflection.klass.name)
                raise ArgumentError, "#{reflection.klass.name} is not available to MCP tools" if parent_model.nil?

                scope = CmAdmin::Authorization.policy_scope(parent_model.name, :index, missing: :none)
                parent = CmAdmin::Authorization.find_record(scope, args[fk])
                CmAdmin::Authorization.authorize!(parent_model.name, parent, :show, missing: :deny)
                args[fk] = parent.id
              end
            end

            def tool_description(cm_model)
              "Create a #{cm_model.name} using the fields of its cm-admin form. " \
                "For fields with x-helper-method, call fetch_options first to get valid values. " \
                "Values outside a select field's options are rejected. " \
                "#{cm_model.name} is defined as #{cm_model.description}"
            end
          end
        end
      end
    end
  end
end
