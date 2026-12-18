module Catalyst
  module ViewHelpers
    module WidgetHelper
      include Pagy::Backend

      def render_chart(ar_object, source, title, description, chart_type, chart_attrs)
        content_tag(:div, class: "ct-chart") do
          data_source = widget_data(ar_object, source)
          concat(content_tag(:h5, title, class: "chart-heading"))
          concat(content_tag(:p, description, class: "card-description")) if description.present?
          if data_source.is_a?(String)
            concat(chart_alert(data_source, :warning))
          elsif data_source.nil? || (data_source.respond_to?(:empty?) && data_source.empty?)
            concat(chart_alert("No data available", :info))
          else
            concat(chart_component(chart_type, data_source, chart_attrs))
          end
        end
      rescue => e
        content_tag(:div, chart_alert("Error rendering chart: #{e.message}", :danger), class: "ct-chart")
      end

      def render_metric(ar_object, source, title, description, align: nil)
        data_source = widget_data(ar_object, source)
        # A metric is a number, or {value:, previous:} / {value:, change:} to show a trend.
        figures = data_source.is_a?(Hash) ? data_source.symbolize_keys.slice(:value, :previous, :change, :period) : {value: data_source}
        figures = {value: data_source} unless figures.key?(:value)
        render Catalyst::UI::MetricCard::Component.new(title:, description:, align:, **figures)
      end

      def render_table(ar_object, table_widget)
        table_records = fetch_table_records(table_widget, ar_object)
        table_model = table_widget.associated_model_name&.constantize || ar_object.name.constantize
        pagy, paginated_records = paginate_table_records(table_records, table_widget)
        render partial: "catalyst/main/dashboard_table", locals: {
          table: table_widget,
          records: paginated_records,
          table_model:,
          pagy:
        }
      end

      def fetch_table_records(table_widget, ar_object)
        table_model = table_widget.associated_model_name&.constantize || ar_object.name.constantize
        policy_scoped_records = Catalyst::Authorization.policy_scope(table_model.name, :index, table_model)
        method_name = table_widget.source_method
        scoped_filters = scope_filters_to_dashboard(Catalyst::Utils.decode_filter_params(params[:filters]) || {})
        scoped_sort = scoped_sort_params(table_widget)
        ar_object.send(method_name, policy_scoped_records, scoped_filters, scoped_sort)
      end

      def collect_dashboard_widgets(fields)
        widgets = []
        fields&.each do |field|
          if field.is_a?(Catalyst::Models::Row)
            field.sections&.each { |section| collect_section_widgets(section, widgets) }
            field.widgets&.each { |widget| widgets << widget }
          elsif field.is_a?(Catalyst::Models::Section)
            collect_section_widgets(field, widgets)
          end
        end
        widgets
      end

      def collect_section_widgets(section, widgets)
        section = evaluate_dynamic_section(section, @ar_object) if respond_to?(:evaluate_dynamic_section, true)
        section.widgets&.each { |widget| widgets << widget }
      end

      def widget_name(widget)
        name = case widget
        when Catalyst::Models::Table then widget.source_method
        when Catalyst::Models::Alert then widget.header
        else widget.field_name
        end
        name&.to_s&.parameterize&.underscore || "widget"
      end

      def dashboard_widget_path_base
        "#{Catalyst::Engine.mount_path}/#{@model.route_key}/#{@current_action.name}"
      end

      def dashboard_widgets
        @dashboard_widgets ||= collect_dashboard_widgets(@model.available_fields[@current_action.name.to_sym])
      end

      # Ids are resolved on a later request, so they must not depend on the widget's absolute position in the list.
      def dashboard_widget_id(widget)
        name = widget_name(widget)
        position = dashboard_widgets.index(widget)
        if position.nil?
          Catalyst.report_error(ArgumentError.new("dashboard widget not in dashboard_widgets"), widget: name)
          position = dashboard_widgets.size
        end
        ordinal = dashboard_widgets.take(position).count { |candidate| widget_name(candidate) == name }
        digest = Digest::SHA256.hexdigest("#{name}-#{ordinal}").first(8)
        "#{name}_#{digest}"
      end

      private

      # Dashboards pass the permitted scope and filters (a method gets as many as it accepts);
      # show pages pass the record.
      def widget_data(ar_object, source)
        if ar_object.is_a?(ActiveRecord::Base)
          return source.is_a?(Proc) ? source.call(ar_object) : ar_object.public_send(source)
        end

        arguments = [apply_permission_scope(ar_object), scope_filters_to_dashboard(Catalyst::Utils.decode_filter_params(params[:filters]) || {})]
        return source.call(*arguments) if source.is_a?(Proc)

        accepted = accepted_arguments(ar_object, source, arguments)
        # A method that takes no records can only be limited to the permitted ones by calling it on them.
        (accepted.empty? ? arguments.first : ar_object).send(source, *accepted)
      end

      def accepted_arguments(owner, name, arguments)
        parameters = (owner.respond_to?(:klass) ? owner.klass : owner).method(name).parameters
        return arguments if parameters.any? { |type, _name| type == :rest }

        arguments.first(parameters.count { |type, _name| %i[req opt].include?(type) })
      rescue NameError
        arguments
      end

      # The alert component prints its header as HTML, so the message is escaped here.
      def chart_alert(message, type)
        render Catalyst::UI::Alert::Component.new(header: ERB::Util.html_escape(message), type:, class: "mb-0")
      end

      def chart_component(chart_type, data_source, chart_attrs)
        return chart_alert("Unsupported chart type: #{chart_type}", :warning) unless Catalyst::Charts::OptionBuilder.supported?(chart_type)

        attrs = (chart_attrs || {}).deep_symbolize_keys
        options = attrs[:options] || {}
        theme = Catalyst::Charts::Theme.name_for(attrs[:theme])
        option = Catalyst::Charts::OptionBuilder.new(
          type: chart_type,
          data: data_source,
          vertical: options[:vertical] || attrs[:vertical],
          label: options[:label] || attrs[:label],
          options: options.except(:vertical, :label),
          theme: attrs[:theme],
          **attrs.slice(:min, :max, :grades, :x_label, :y_label, :unit, :decimals, :colors, :date_format, :highlight, :animation)
        ).build
        render Catalyst::UI::Chart::Component.new(option:, theme: theme || false, **attrs.slice(:height, :width, :unit))
      end

      def scoped_sort_params(table_widget)
        sort_params = params[:sort]
        return {} unless sort_params.respond_to?(:permit)

        permitted_sort_keys = Array(table_widget.sort_columns).to_h { |sort| [sort.column, %i[dir type]] }
        permitted = sort_params.permit(permitted_sort_keys).to_h
        table_widget.sort_columns.to_a.each do |sort|
          permitted[sort.column] = sort.normalize_params(permitted[sort.column]) if permitted.key?(sort.column)
        end
        permitted
      end

      def scope_filters_to_dashboard(all_filters, current_action = @current_action)
        return {} unless all_filters.present? && current_action.present?

        permitted_filters = all_filters.respond_to?(:permit!) ? all_filters.permit! : all_filters
        all_filters = permitted_filters.to_h.with_indifferent_access.deep_symbolize_keys
        dashboard_filters = current_action.filters || []
        return {} unless dashboard_filters.present?

        valid_filter_columns = dashboard_filters.map(&:db_column_name).compact.map(&:to_s)
        scoped_filters = %i[multi_select single_select date range string].each_with_object({}) do |filter_type, hash|
          next unless all_filters[filter_type].present?

          filter_data = all_filters[filter_type].respond_to?(:permit!) ? all_filters[filter_type].permit! : all_filters[filter_type]
          hash[filter_type] = filter_data.select do |key, _value|
            valid_filter_columns.include?(key.to_s)
          end
        end
        scoped_filters[:search] = all_filters[:search] if all_filters[:search].present?
        scoped_filters
      end

      def fetch_records_with_scopes(table_widget, policy_scoped_records)
        table_records = policy_scoped_records
        if table_widget.default_scopes.present?
          table_widget.default_scopes.each do |scope_name|
            if table_records.respond_to?(scope_name)
              table_records = table_records.send(scope_name)
            elsif table_records.klass.respond_to?(scope_name)
              table_records = table_records.merge(table_records.klass.send(scope_name))
            end
          end
        end
        apply_eager_loading(table_records, table_widget)
      end

      def apply_eager_loading(table_records, table_widget)
        if table_records.is_a?(ActiveRecord::Relation) &&
            !table_records.group_values.present? &&
            table_widget.eager_load_associations.present?
          table_records.lazy_preload(*table_widget.eager_load_associations)
        else
          table_records
        end
      end

      def paginate_table_records(table_records, table_widget)
        if table_records.is_a?(Array)
          paginate_array_records(table_records, table_widget)
        elsif table_records.is_a?(ActiveRecord::Relation) && table_records.group_values.present?
          paginate_grouped_records(table_records, table_widget)
        else
          pagy(table_records, items: table_widget.per_page)
        end
      end

      def paginate_array_records(table_records, table_widget)
        page = validate_page_number(table_records.size, table_widget.per_page)
        pagy = Pagy.new(count: table_records.size, page:, items: table_widget.per_page, overflow: :empty_page)
        paginated_records = table_records[pagy.offset, pagy.items] || []
        [pagy, paginated_records]
      end

      def paginate_grouped_records(table_records, table_widget)
        all_records = table_records.to_a
        page = (params[:page] || 1).to_i
        pagy = Pagy.new(count: all_records.size, page:, items: table_widget.per_page)
        paginated_records = all_records[pagy.offset, pagy.items] || []
        [pagy, paginated_records]
      end

      def validate_page_number(total_count, per_page)
        page = (params[:page] || 1).to_i
        total_pages = (total_count.to_f / per_page).ceil
        page = 1 if page > total_pages && total_pages.positive?
        page
      end

      def apply_permission_scope(ar_object)
        model_class = ar_object.name.constantize
        dashboard_scope_name = get_dashboard_permission_scope(model_class)
        ar_object.send(dashboard_scope_name)
      end

      def get_dashboard_permission_scope(model_class)
        return nil unless defined?(@current_action) && @current_action.present?

        permission = find_permission_by(model_class, @current_action)
        permission&.scope_name
      end
    end
  end
end
