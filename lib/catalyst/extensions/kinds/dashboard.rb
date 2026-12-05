module Catalyst
  module Extensions
    module Kinds
      # A dashboard over the model's index records. It reuses the index filters, so filtering the dashboard narrows
      # every widget, and widgets read the records inside the user's index permission scope. A widget can also read a
      # has_many/has_one association of those records (e.g. a blog's comments), which needs index permission on the
      # associated model too.
      class Dashboard < Base
        WIDGET_TYPES = %w[metric chart].freeze
        AGGREGATES = {"count" => :count, "sum" => :sum, "average" => :average, "minimum" => :minimum, "maximum" => :maximum}.freeze
        PERIODS = %w[day week month quarter year].freeze
        CHART_TYPES = %w[line area bar horizontal_bar pie donut].freeze
        NUMERIC_TYPES = %i[integer decimal float bigint].freeze
        DATE_TYPES = %i[date datetime timestamp timestamptz].freeze
        LABEL_METHODS = %i[display_name name title full_name email].freeze
        MAX_WIDGETS = 12
        MAX_GROUPS = 50

        permission :index
        describe "A dashboard of metrics and charts over the index records, filtered by the index filters.",
          filters: "optional index filter names to offer (\"search\" or a column); default: all index filters",
          description: "optional page description",
          widgets: "list of up to 12 widgets: {type: metric|chart, title, aggregate: count|sum|average|minimum|maximum, " \
            "column (numeric, for sum/average/minimum/maximum), group_by (column or belongs_to name, charts), " \
            "period: day|week|month|quarter|year (when group_by is a date), chart_type: line|area|bar|horizontal_bar|pie|donut, " \
            "association (has_many name to read instead of the records), where: {column => value or [values]}, " \
            "trend: {column, period} (metrics: compare with the previous period), limit (top groups, default 10), col_size: 3-12}",
          icon: "optional Font Awesome class"

        def build
          action = Catalyst::Models::Action.new(
            name: action_name, display_name: extension.label, model_name: ct_model.name, action_type: :dashboard, verb: :get,
            path: path(member: false), icon_name:, page_title: extension.label,
            page_description: settings[:description].presence, show_on_index: true
          )
          action.filters = chosen_filters
          row = Catalyst::Models::Row.new(action, ct_model, nil, nil) {}
          widgets.each { |widget| row.widgets << build_widget(widget) }
          Catalyst::Extension::Built.new(mark(action), [row])
        end

        private

        def index_filters = Array(code_action(:index)&.filters).compact

        def filter_name(filter) = (filter.filter_type == :search) ? "search" : filter.db_column_name.to_s

        def chosen_filters
          names = settings[:filters]
          return index_filters if names.nil?

          index_filters.select { |filter| Array(names).map(&:to_s).include?(filter_name(filter)) }
        end

        def widgets = Array(settings[:widgets]).map { |widget| widget.to_h.with_indifferent_access }

        def validate
          return error("#{ct_model.name} has no index action") unless code_action(:index)

          text_setting(:description)
          validate_filters
          list = Array(settings[:widgets])
          return error("widgets must list between 1 and #{MAX_WIDGETS} widgets") unless list.size.between?(1, MAX_WIDGETS)
          return error("each widget must be an object") unless list.all? { |widget| widget.is_a?(Hash) }

          widgets.each_with_index { |widget, index| validate_widget(widget, "widget #{index + 1}") }
        end

        def validate_filters
          names = settings[:filters]
          return if names.nil?

          unknown = Array(names).map(&:to_s) - index_filters.map { |filter| filter_name(filter) }
          error("filters #{unknown.to_sentence} are not index filters of #{ct_model.name}") if unknown.any?
        end

        def validate_widget(widget, label)
          return error("#{label}: type must be #{WIDGET_TYPES.to_sentence(last_word_connector: " or ")}") unless WIDGET_TYPES.include?(widget[:type].to_s)
          return error("#{label}: title is required (at most 60 characters)") unless widget[:title].is_a?(String) && widget[:title].length.between?(1, 60)

          source = source_model(widget)
          if source.nil?
            return error("#{label}: association #{widget[:association]} is not a has_many or has_one of #{ct_model.name} " \
              "whose model is in Catalyst")
          end

          validate_aggregate(widget, source, label)
          validate_where(widget, source, label)
          (widget[:type].to_s == "chart") ? validate_chart(widget, source, label) : validate_trend(widget, source, label)
          col_size = widget[:col_size]
          error("#{label}: col_size must be between 3 and 12") unless optional_integer_in?(col_size, 3..12)
        end

        def validate_aggregate(widget, source, label)
          aggregate = (widget[:aggregate].presence || "count").to_s
          return error("#{label}: aggregate must be one of #{AGGREGATES.keys.to_sentence}") unless AGGREGATES.key?(aggregate)
          return if aggregate == "count"

          error("#{label}: column must be a numeric column of #{source.name}") unless column_of_type?(source, widget[:column], NUMERIC_TYPES)
        end

        def validate_where(widget, source, label)
          where = widget[:where]
          return if where.nil?
          return error("#{label}: where must map columns to values") unless where.is_a?(Hash) && where.size <= 5

          readable = FieldAllowlist.readable_columns(source)
          where.each do |column, value|
            error("#{label}: where column #{column} is not a column of #{source.name}") unless readable.include?(column.to_s)
            error("#{label}: where #{column} must be a value or a list of values") unless Array(value).all? { |item| scalar?(item) }
          end
        end

        def validate_chart(widget, source, label)
          error("#{label}: chart_type must be one of #{CHART_TYPES.to_sentence}") unless CHART_TYPES.include?((widget[:chart_type].presence || "bar").to_s)
          group = group_column(source, widget[:group_by])
          return error("#{label}: group_by must be a column or belongs_to association of #{source.name}") if group.nil?

          if column_of_type?(source, group, DATE_TYPES)
            error("#{label}: period must be one of #{PERIODS.to_sentence}") unless PERIODS.include?((widget[:period].presence || "month").to_s)
          elsif widget[:period].present?
            error("#{label}: period only applies when group_by is a date column")
          end
          limit = widget[:limit]
          error("#{label}: limit must be between 1 and #{MAX_GROUPS}") unless optional_integer_in?(limit, 1..MAX_GROUPS)
        end

        def validate_trend(widget, source, label)
          trend = widget[:trend]
          return if trend.nil?
          return error("#{label}: trend must be {column, period}") unless trend.is_a?(Hash)

          error("#{label}: trend column must be a date column of #{source.name}") unless column_of_type?(source, trend["column"] || trend[:column], DATE_TYPES)
          error("#{label}: trend period must be one of #{PERIODS.to_sentence}") unless PERIODS.include?((trend["period"] || trend[:period]).to_s)
        end

        def optional_integer_in?(value, range) = value.nil? || (value.is_a?(Integer) && range.cover?(value))

        def column_of_type?(source, column, types)
          column = column.to_s
          FieldAllowlist.readable_columns(source).include?(column) && types.include?(source.columns_hash[column].type)
        end

        def association_reflection(name)
          return if name.blank?

          reflection = ar_model.reflect_on_association(name.to_s.to_sym)
          reflection if reflection && %i[has_many has_one].include?(reflection.macro) && !reflection.polymorphic?
        end

        def source_model(widget)
          return ar_model if widget[:association].blank?

          klass = association_reflection(widget[:association])&.klass
          klass if klass && Catalyst::Model.find_by(name: klass.name)
        rescue NameError
          nil
        end

        def group_column(source, group_by)
          name = group_by.to_s
          return name if FieldAllowlist.readable_columns(source).include?(name)

          reflection = source.reflect_on_association(name.to_sym) if name.present?
          reflection.foreign_key.to_s if reflection&.macro == :belongs_to && !reflection.polymorphic?
        end

        def build_widget(widget)
          attributes = {title: widget[:title], col_size: widget[:col_size] || ((widget[:type].to_s == "chart") ? 12 : 4)}
          data = data_block(widget)
          if widget[:type].to_s == "chart"
            Catalyst::Models::Chart.new(:"#{key}_#{widget[:title].parameterize(separator: "_")}",
              attributes.merge(chart_type: (widget[:chart_type].presence || "bar").to_sym), &data)
          else
            Catalyst::Models::MetricCard.new(:"#{key}_#{widget[:title].parameterize(separator: "_")}", attributes, &data)
          end
        end

        # Everything the block uses was validated above and is captured here as symbols, column names and plain
        # values; the block only composes ActiveRecord calls from them.
        def data_block(widget)
          source = source_model(widget)
          reflection = association_reflection(widget[:association])
          aggregate = AGGREGATES.fetch((widget[:aggregate].presence || "count").to_s)
          column = widget[:column].presence&.to_s
          where = widget[:where].to_h.transform_keys(&:to_s)
          chart = widget[:type].to_s == "chart"
          group = (group_column(source, widget[:group_by]) if chart)
          period = ((widget[:period].presence || "month").to_sym if group && column_of_type?(source, group, DATE_TYPES))
          label_reflection = source.reflect_on_association(widget[:group_by].to_s.to_sym) if group && widget[:group_by].to_s != group
          limit = widget[:limit] || 10
          trend = widget[:trend]&.to_h&.with_indifferent_access
          calculate = ->(relation) { (aggregate == :count) ? relation.count : relation.public_send(aggregate, column) }

          lambda do |scope, *_filters|
            relation = reflection ? Kinds::Dashboard.association_relation(scope, reflection) : scope
            next(chart ? {} : 0) if relation.nil?

            relation = relation.where(where) if where.present?
            if group
              Kinds::Dashboard.grouped(relation, group, period, label_reflection, limit, calculate)
            elsif trend
              Kinds::Dashboard.trend(relation, trend[:column], trend[:period].to_sym, calculate)
            else
              calculate.call(relation)
            end
          end
        end

        class << self
          # Records of the association that belong to the visible, filtered records, inside the user's index scope on
          # the associated model. Nil when the user cannot see that model at all.
          def association_relation(scope, reflection)
            klass = reflection.klass
            return unless Catalyst::Authorization.allowed?(klass.name, klass, "index")

            ids = scope.unscope(:select, :order).joins(reflection.name).select(klass.arel_table[klass.primary_key])
            Catalyst::Authorization.policy_scope(klass.name, "index", klass.where(klass.primary_key => ids), missing: :none)
          end

          def grouped(relation, column, period, label_reflection, limit, calculate)
            if period
              calculate.call(relation.group_by_period(period, column))
            else
              result = calculate.call(relation.group(column)).sort_by { |_group, value| -value.to_f }.first(limit).to_h
              if label_reflection
                relabel(result, label_reflection.klass)
              else
                result.transform_keys { |group| group.nil? ? "None" : group }
              end
            end
          end

          def trend(relation, column, period, calculate)
            current = Time.current.public_send(:"all_#{period}")
            length = (period == :quarter) ? 3.months : 1.public_send(period)
            previous = (current.begin - length)..(current.begin - 1.second)
            {value: calculate.call(relation.where(column => current)), previous: calculate.call(relation.where(column => previous)),
             period: "last #{period}"}
          end

          # Group keys are foreign keys; names are shown only when the user may see the associated records.
          def relabel(result, klass)
            visible = Catalyst::Model.find_by(name: klass.name).nil? || Catalyst::Authorization.allowed?(klass.name, klass, "index")
            records = visible ? klass.where(klass.primary_key => result.keys.compact).index_by(&:id) : {}
            result.transform_keys do |id|
              record = records[id]
              method = record && LABEL_METHODS.find { |name| record.respond_to?(name) && record.public_send(name).present? }
              if method
                record.public_send(method).to_s
              else
                (id.nil? ? "None" : "#{klass.model_name.human} #{id}")
              end
            end
          end
        end
      end
    end
  end
end
