module Catalyst
  module Mcp
    module Tools
      module Global
        class CurrentUserTool < Base
          tool_name "current_user"
          description "Get the currently authenticated user (the owner of the personal access token)."
          input_schema({type: "object", properties: {}})
          annotations read_only_hint: true, idempotent_hint: true

          class << self
            def perform(_args, _server_context)
              ct_model = Catalyst::Model.find_by(name: ::Current.user.class.name)
              RecordSerializer.show(::Current.user, ct_model)
            end
          end
        end
      end
    end
  end
end
