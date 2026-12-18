module Catalyst
  module Actions
    module Helpers
      module ImportAuthorization
        MISSING_RECORD_MESSAGE = "a member import needs the record it imports into".freeze

        private

        # Returns the record to import into, or nil for a collection import.
        def authorize_import!(record_id)
          raise Catalyst::NotAuthorizedError, MISSING_RECORD_MESSAGE if member_import? && record_id.blank?

          record = find_import_record(record_id) if record_id.present?
          return record if Catalyst::Authorization.allowed?(model.name, record || model.ar_model, "import")

          raise Catalyst::NotAuthorizedError, "not allowed to import #{model.name}"
        end

        def member_import?
          model.find_action("import")&.route_type.to_s == "member"
        end

        def find_import_record(id)
          Catalyst::Authorization.policy_scope(model.name, "import").find_by(id:) || raise(Catalyst::NotAuthorizedError, Catalyst::Authorization::OUT_OF_SCOPE_MESSAGE)
        end
      end
    end
  end
end
