module Catalyst
  module Workflows
    module Steps
      # Reads the target model's records the way its index page does: inside the owner's index permission scope, with
      # the index filters, sort columns and columns the admin screen already defines.
      class Query < Base
        DEFAULT_LIMIT = 100
        MAX_COLUMNS = 20

        describe "Reads records of the target model using its index page filters, columns and sort options.",
          filters: "optional {filter name => value or [values]} using the model's index filters",
          relative_dates: "optional {date filter name => #{RelativeDates::PRESETS.join("|")}}, resolved on every run",
          columns: "optional list of index column names to include (default: all index columns)",
          sort_column: "optional index sort column",
          sort_direction: "asc|desc (default desc)",
          limit: "rows to read, 1-#{MAX_ROWS} (default #{DEFAULT_LIMIT})"

        def call(context)
          Catalyst::Authorization.authorize!(ct_model.name, ar_model, :index, missing: :deny)
          records = Catalyst::Authorization.policy_scope(ct_model.name, :index, missing: :none)
          records = Catalyst::Mcp::Filters.apply(records, ct_model, resolved_filters(context), strict: true)
          records = records.reorder(config["sort_column"] => sort_direction) if config["sort_column"].present?

          context.total_count = records.count
          context.columns = chosen_columns
          context.rows = records.limit(limit).map do |record|
            values = Catalyst::Mcp::RecordSerializer.fields(record, ct_model, :index).slice(*chosen_columns.keys)
            Context::Row.new(values, Catalyst.record_url_for(record))
          end
          {total_count: context.total_count, rows_read: context.rows.size}
        end

        class << self
          # Keyed the way Catalyst::Mcp::Filters expects: a filter's first column (the first searched column for search).
          def index_filters(ct_model)
            Array(Catalyst::Models::Action.find_by(ct_model, name: "index")&.filters).compact
              .index_by { |filter| Array(filter.db_column_name).first.to_s }.except("")
          end

          def index_columns(ct_model)
            Array(Catalyst::Mcp::ToolSchema.action_fields(ct_model, :index)).each_with_object({}) do |field, columns|
              key = Catalyst::Mcp::ToolSchema.field_key(field)
              columns[key] = (field.try(:header).presence || key.humanize).to_s if key.present?
            end
          end

          def sort_columns(ct_model) = ct_model.sort_columns.map { |sort| sort.column.to_s }
        end

        private

        def index_filters = @index_filters ||= self.class.index_filters(ct_model)

        def index_columns = @index_columns ||= self.class.index_columns(ct_model)

        def sort_columns = self.class.sort_columns(ct_model)

        def validate
          return error("#{ct_model.name} has no index page to read from") if Catalyst::Models::Action.find_by(ct_model, name: "index").nil?

          validate_filters
          validate_relative_dates
          validate_columns
          validate_sort
          limit
        end

        def validate_filters
          filters = config["filters"]
          return if filters.nil?
          return error("filters must map filter names to values") unless filters.is_a?(Hash)

          filters.each do |name, value|
            next error("#{name} is not an index filter of #{ct_model.name}; allowed: #{index_filters.keys.to_sentence}") unless index_filters.key?(name)

            valid = value.is_a?(Array) ? value.all? { |item| scalar?(item) } : scalar?(value)
            error("filter #{name} must be a value or a list of values") unless valid && Array(value).compact_blank.any?
          end
        end

        def validate_relative_dates
          dates = config["relative_dates"]
          return if dates.nil?
          return error("relative_dates must map date filter names to presets") unless dates.is_a?(Hash)

          dates.each do |name, preset|
            error("#{name} is not a date filter of #{ct_model.name}") unless index_filters[name]&.filter_type&.to_sym == :date
            error("#{name} must be one of #{RelativeDates::PRESETS.to_sentence(last_word_connector: " or ")}") unless RelativeDates::PRESETS.include?(preset)
          end
        end

        def validate_columns
          columns = config["columns"]
          return if columns.nil?
          return error("columns must be a list of up to #{MAX_COLUMNS} column names") unless columns.is_a?(Array) && columns.size.between?(1, MAX_COLUMNS)

          unknown = columns.map(&:to_s) - index_columns.keys
          error("#{unknown.to_sentence} #{(unknown.size == 1) ? "is not an index column" : "are not index columns"}; allowed: #{index_columns.keys.to_sentence}") if unknown.any?
        end

        def validate_sort
          column = config["sort_column"]
          error("sort_column must be one of #{sort_columns.to_sentence}") if column.present? && sort_columns.exclude?(column.to_s)
          error("sort_direction must be asc or desc") if config["sort_direction"].present? && %w[asc desc].exclude?(config["sort_direction"])
        end

        def limit = integer_setting("limit", range: 1..MAX_ROWS, default: DEFAULT_LIMIT)

        def sort_direction = (config["sort_direction"] == "asc") ? :asc : :desc

        def chosen_columns
          wanted = Array(config["columns"]).map(&:to_s)
          wanted.empty? ? index_columns : index_columns.slice(*wanted)
        end

        def resolved_filters(context)
          dates = config.fetch("relative_dates", {}).to_h { |name, preset| [name, RelativeDates.filter_value(preset, context.now)] }
          config.fetch("filters", {}).merge(dates)
        end
      end
    end
  end
end
