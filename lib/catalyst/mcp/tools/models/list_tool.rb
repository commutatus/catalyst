module Catalyst
  module Mcp
    module Tools
      module Models
        class ListTool < Base
          action_suffix "list"

          class << self
            def permission_action = "index"
          end

          class << self
            def configure(tool)
              tool.description tool_description(tool.ct_model)
              tool.input_schema({type: "object", properties: input_schema_properties(tool.ct_model)})
              tool.output_schema output_schema_properties(tool.ct_model)
            end

            def perform(args, _server_context)
              Catalyst::Authorization.authorize!(model.name, model, :index, missing: :deny)
              records = Catalyst::Authorization.policy_scope(model.name, :index, missing: :none)
              records = Filters.apply(records, ct_model, args["filters"] || {})
              if args["sort_column"]
                records = safe_order(records, args["sort_column"], args["sort_direction"] || "asc")
              end
              paginate(records, args)
            end

            private

            def safe_order(records, sort_column, sort_direction)
              return records unless ct_model.sort_columns.map { |sort| sort.column.to_s }.include?(sort_column.to_s)
              return records unless %w[asc desc].include?(sort_direction.to_s.downcase)

              records.order(sort_column => sort_direction.to_sym)
            end

            def paginate(records, args)
              per_page = (args["per_page"] || 20).to_i.clamp(1, 100)
              page = [(args["page"] || 1).to_i, 1].max
              total_count = records.count
              total_pages = (total_count.to_f / per_page).ceil
              page_records = records.limit(per_page).offset((page - 1) * per_page)
              data = page_records.map do |record|
                RecordSerializer.fields(record, ct_model, :index).merge(
                  "friendly_id" => record.try(:formatted_id).presence || record.try(:friendly_id).presence,
                  "record_url" => ::Catalyst.record_url_for(record)
                )
              end

              {
                data:,
                pagination: {
                  current_page: page,
                  per_page:,
                  total_count:,
                  total_pages:,
                  has_more: page < total_pages
                }
              }
            end

            def output_schema_properties(ct_model)
              properties = ToolSchema.index_properties(ct_model)
              {
                type: "object",
                properties: {
                  data: {
                    type: "array",
                    items: {type: "object", properties: properties}
                  },
                  pagination: {
                    type: "object",
                    properties: {
                      current_page: {type: "integer"},
                      per_page: {type: "integer"},
                      total_count: {type: "integer"},
                      total_pages: {type: "integer"},
                      has_more: {type: "boolean"}
                    }
                  }
                }
              }
            end

            def input_schema_properties(model)
              sort_columns = model.sort_columns.map(&:column)
              properties = {
                page: {type: "integer", description: "Page number (default: 1)"},
                per_page: {type: "integer", description: "Records per page (default: 20, max: 100)"},
                sort_column: {
                  type: "string",
                  description: "Column to sort by",
                  enum: sort_columns
                },
                sort_direction: {type: "string", enum: %w[asc desc], description: "Sort direction"}
              }
              filters = ToolSchema.filters_property(model)
              properties[:filters] = filters if filters
              properties
            end

            def tool_description(ct_model)
              "List #{ct_model.name.pluralize} with pagination, filtering and sorting. " \
                "#{ct_model.name.pluralize} are defined as #{ct_model.description}"
            end
          end
        end
      end
    end
  end
end
