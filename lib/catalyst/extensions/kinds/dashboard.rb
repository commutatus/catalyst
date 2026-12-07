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
        MAX_TITLE_LENGTH = 60

        # One stored widget's settings, with the defaults applied.
        Widget = Struct.new(:settings, :position) do
          def [](name) = settings[name]
          def name = "widget #{position}"
          def chart? = settings[:type].to_s == "chart"
          def aggregate = (settings[:aggregate].presence || "count").to_s
          def chart_type = (settings[:chart_type].presence || "bar").to_s
          def period = (settings[:period].presence || "month").to_s
          def col_size = settings[:col_size] || (chart? ? 12 : 4)
          def limit = settings[:limit] || 10
        end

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

        def self.index_filters(ct_model) = Array(ct_model.defined_actions.find { |action| action.name == "index" }&.filters).compact

        def self.filter_name(filter) = (filter.filter_type == :search) ? "search" : filter.db_column_name.to_s

        def build
          action = Catalyst::Models::Action.new(
            **action_attributes(member: false), action_type: :dashboard, verb: :get, page_title: label,
            page_description: settings[:description].presence, show_on_index: true
          )
          action.filters = chosen_filters
          row = Catalyst::Models::Row.new(action, ct_model, nil, nil) {}
          widgets.each { |widget| row.widgets << build_widget(widget) }
          built(action, [row])
        end

        private

        def index_filters = self.class.index_filters(ct_model)

        def chosen_filter_names = (Array(settings[:filters]).map(&:to_s) unless settings[:filters].nil?)

        def chosen_filters
          names = chosen_filter_names
          return index_filters if names.nil?

          index_filters.select { |filter| names.include?(self.class.filter_name(filter)) }
        end

        def widgets
          Array(settings[:widgets]).map.with_index(1) { |widget, position| Widget.new(widget.to_h.with_indifferent_access, position) }
        end

        def widget_error(widget, message) = error("#{widget.name}: #{message}")

        def validate
          return error("#{ct_model.name} has no index action") unless code_action(:index)

          validate_text(:description)
          validate_filters
          list = Array(settings[:widgets])
          return error("widgets must list between 1 and #{MAX_WIDGETS} widgets") unless list.size.between?(1, MAX_WIDGETS)
          return error("each widget must be an object") unless list.all? { |widget| widget.is_a?(Hash) }

          widgets.each { |widget| validate_widget(widget) }
        end

        def validate_filters
          unknown = Array(chosen_filter_names) - index_filters.map { |filter| self.class.filter_name(filter) }
          error("filters #{unknown.to_sentence} are not index filters of #{ct_model.name}") if unknown.any?
        end

        def validate_widget(widget)
          return widget_error(widget, "type must be #{WIDGET_TYPES.to_sentence(last_word_connector: " or ")}") unless WIDGET_TYPES.include?(widget[:type].to_s)
          unless widget[:title].is_a?(String) && widget[:title].length.between?(1, MAX_TITLE_LENGTH)
            return widget_error(widget, "title is required (at most #{MAX_TITLE_LENGTH} characters)")
          end

          source = source_model(widget)
          if source.nil?
            return widget_error(widget, "association #{widget[:association]} is not a has_many or has_one of #{ct_model.name} " \
              "whose model is in Catalyst")
          end

          validate_aggregate(widget, source)
          validate_where(widget, source)
          widget.chart? ? validate_chart(widget, source) : validate_trend(widget, source)
          widget_error(widget, "col_size must be between 3 and 12") unless optional_integer_in?(widget[:col_size], 3..12)
        end

        def validate_aggregate(widget, source)
          return widget_error(widget, "aggregate must be one of #{AGGREGATES.keys.to_sentence}") unless AGGREGATES.key?(widget.aggregate)
          return if widget.aggregate == "count" || column_of_type?(source, widget[:column], NUMERIC_TYPES)

          widget_error(widget, "column must be a numeric column of #{source.name}")
        end

        def validate_where(widget, source)
          where = widget[:where]
          return if where.nil?
          return widget_error(widget, "where must map columns to values") unless column_map?(where)

          where.each do |column, value|
            widget_error(widget, "where column #{column} is not a column of #{source.name}") unless readable_column?(source, column)
            widget_error(widget, "where #{column} must be a value or a list of values") unless scalar_or_list?(value)
          end
        end

        def validate_chart(widget, source)
          widget_error(widget, "chart_type must be one of #{CHART_TYPES.to_sentence}") unless CHART_TYPES.include?(widget.chart_type)
          group = group_column(source, widget[:group_by])
          return widget_error(widget, "group_by must be a column or belongs_to association of #{source.name}") if group.nil?

          if column_of_type?(source, group, DATE_TYPES)
            widget_error(widget, "period must be one of #{PERIODS.to_sentence}") unless PERIODS.include?(widget.period)
          elsif widget[:period].present?
            widget_error(widget, "period only applies when group_by is a date column")
          end
          widget_error(widget, "limit must be between 1 and #{MAX_GROUPS}") unless optional_integer_in?(widget[:limit], 1..MAX_GROUPS)
        end

        def validate_trend(widget, source)
          trend = widget[:trend]
          return if trend.nil?
          return widget_error(widget, "trend must be {column, period}") unless trend.is_a?(Hash)

          widget_error(widget, "trend column must be a date column of #{source.name}") unless column_of_type?(source, trend[:column], DATE_TYPES)
          widget_error(widget, "trend period must be one of #{PERIODS.to_sentence}") unless PERIODS.include?(trend[:period].to_s)
        end

        def optional_integer_in?(value, range) = value.nil? || (value.is_a?(Integer) && range.cover?(value))

        def column_of_type?(source, column, types)
          readable_column?(source, column) && types.include?(source.columns_hash[column.to_s].type)
        end

        def association_reflection(name)
          return if name.blank?

          reflection = ar_model.reflect_on_association(name.to_s.to_sym)
          reflection if reflection && %i[has_many has_one].include?(reflection.macro) && !reflection.polymorphic?
        end

        # The model a widget reads: the dashboard's own, or the Catalyst model behind its association.
        def source_model(widget)
          return ar_model if widget[:association].blank?

          klass = association_reflection(widget[:association])&.klass
          klass if klass && Catalyst::Model.find_by(name: klass.name)
        rescue NameError
          nil
        end

        # A readable column, or the foreign key of a belongs_to association.
        def group_column(source, group_by)
          name = group_by.to_s
          return name if readable_column?(source, name)

          reflection = source.reflect_on_association(name.to_sym) if name.present?
          reflection.foreign_key.to_s if reflection&.macro == :belongs_to && !reflection.polymorphic?
        end

        def build_widget(widget)
          name = :"#{key}_#{widget[:title].parameterize(separator: "_")}"
          attributes = {title: widget[:title], col_size: widget.col_size}
          if widget.chart?
            Catalyst::Models::Chart.new(name, attributes.merge(chart_type: widget.chart_type.to_sym), &data_block(widget))
          else
            Catalyst::Models::MetricCard.new(name, attributes, &data_block(widget))
          end
        end

        # Everything the block uses was validated above; the block only composes ActiveRecord calls from column names,
        # symbols and plain values.
        def data_block(widget)
          reflection = association_reflection(widget[:association])
          where = widget[:where].to_h.transform_keys(&:to_s)
          figure = widget.chart? ? chart_series(widget) : metric_figure(widget)

          lambda do |scope, *_filters|
            relation = reflection ? association_relation(scope, reflection) : scope
            next(widget.chart? ? {} : 0) if relation.nil?

            figure.call(where.present? ? relation.where(where) : relation)
          end
        end

        def aggregation(widget)
          aggregate = AGGREGATES.fetch(widget.aggregate)
          column = widget[:column].presence&.to_s
          ->(relation) { (aggregate == :count) ? relation.count : relation.public_send(aggregate, column) }
        end

        def metric_figure(widget)
          aggregate = aggregation(widget)
          return aggregate unless widget[:trend]

          column = widget[:trend][:column]
          period = widget[:trend][:period].to_sym
          ->(relation) { compare_with_previous_period(relation, column, period, aggregate) }
        end

        def chart_series(widget)
          aggregate = aggregation(widget)
          source = source_model(widget)
          group = group_column(source, widget[:group_by])
          if column_of_type?(source, group, DATE_TYPES)
            period = widget.period.to_sym
            return ->(relation) { aggregate.call(relation.group_by_period(period, group)) }
          end

          label_reflection = source.reflect_on_association(widget[:group_by].to_s.to_sym) if widget[:group_by].to_s != group
          limit = widget.limit
          lambda do |relation|
            top_groups = aggregate.call(relation.group(group)).sort_by { |_group, value| -value.to_f }.first(limit).to_h
            if label_reflection
              relabel(top_groups, label_reflection.klass)
            else
              top_groups.transform_keys { |group| group.nil? ? "None" : group }
            end
          end
        end

        # Records of the association that belong to the visible, filtered records, inside the user's index scope on
        # the associated model. Nil when the user cannot see that model at all.
        def association_relation(scope, reflection)
          klass = reflection.klass
          return unless Catalyst::Authorization.allowed?(klass.name, klass, "index")

          ids = scope.unscope(:select, :order).joins(reflection.name).select(klass.arel_table[klass.primary_key])
          Catalyst::Authorization.policy_scope(klass.name, "index", klass.where(klass.primary_key => ids), missing: :none)
        end

        def compare_with_previous_period(relation, column, period, aggregate)
          current = Time.current.public_send(:"all_#{period}")
          length = (period == :quarter) ? 3.months : 1.public_send(period)
          previous = (current.begin - length)..(current.begin - 1.second)
          {value: aggregate.call(relation.where(column => current)), previous: aggregate.call(relation.where(column => previous)),
           period: "last #{period}"}
        end

        # Group keys are foreign keys; names are shown only when the user may see the associated records.
        def relabel(result, klass)
          visible = Catalyst::Model.find_by(name: klass.name).nil? || Catalyst::Authorization.allowed?(klass.name, klass, "index")
          records = visible ? klass.where(klass.primary_key => result.keys.compact).index_by(&:id) : {}
          result.transform_keys { |id| group_label(records[id], id, klass) }
        end

        def group_label(record, id, klass)
          label_method = record && LABEL_METHODS.find { |name| record.respond_to?(name) && record.public_send(name).present? }
          return record.public_send(label_method).to_s if label_method

          id.nil? ? "None" : "#{klass.model_name.human} #{id}"
        end
      end
    end
  end
end
