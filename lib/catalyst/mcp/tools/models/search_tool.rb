module Catalyst
  module Mcp
    module Tools
      module Models
        # Free-text search over a model's own configured search: the same :search filter the admin index
        # uses, scoped to the caller's index permission. Built only for models whose index declares a
        # search filter; models without one have nothing to search.
        class SearchTool < Base
          DEFAULT_LIMIT = 10
          MAX_LIMIT = 50

          action_suffix "search"

          class << self
            def available_for?(ct_model)
              ct_model.find_action(:index)&.filters&.any? { |filter| filter.filter_type == :search }
            end

            def permission_action = "index"

            def configure(tool)
              tool.description tool_description(tool.ct_model)
              tool.input_schema input_schema_hash
            end

            def perform(args, _server_context)
              Catalyst::Authorization.authorize!(model.name, model, :index, missing: :deny)
              query = args["query"].to_s.strip
              raise ArgumentError, "Provide a non-empty query" if query.blank?

              records = apply_index_scopes(Catalyst::Authorization.policy_scope(model.name, :index, missing: :none))
              records = Catalyst::Models::Filter.ct_search_filter(query, records, ct_model.find_action(:index).filters)
              limit = args["limit"].to_i.positive? ? [args["limit"].to_i, MAX_LIMIT].min : DEFAULT_LIMIT
              rows = records.limit(limit).map { |record| RecordSerializer.fields(record, ct_model, :index) }
              {data: rows, count: records.count, query:}
            end

            private

            def input_schema_hash
              {
                type: "object",
                properties: {
                  query: {type: "string", description: "Free-text search, matching the model's own search fields"},
                  limit: {
                    type: "integer",
                    description: "Max rows to return (default #{DEFAULT_LIMIT}, at most #{MAX_LIMIT})",
                    minimum: 1,
                    maximum: MAX_LIMIT
                  }
                },
                required: ["query"]
              }
            end

            def tool_description(ct_model)
              "Search #{ct_model.name.pluralize} with the same free-text search the admin index uses. " \
                "#{ct_model.name.pluralize} are defined as #{ct_model.description}"
            end
          end
        end
      end
    end
  end
end
