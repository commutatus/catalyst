module Catalyst
  module Actions
    module Helpers
      module ImportAuthorization
        private

        def authorize_import!(associated_model_id)
          record = find_import_record(associated_model_id) if associated_model_id.present?
          return if Catalyst::Authorization.allowed?(model.name, record || model.ar_model, "import")

          raise ::Pundit::NotAuthorizedError, "not allowed to import #{model.name}"
        end

        def find_import_record(id)
          scoped = Catalyst::Authorization.scope_class(model.name, "import")
          records = scoped ? Catalyst::Authorization.policy_scope(model.name, "import") : model.ar_model
          records.find_by(id:) || raise(::Pundit::NotAuthorizedError, Catalyst::Authorization::OUT_OF_SCOPE_MESSAGE)
        end
      end
    end
  end
end
