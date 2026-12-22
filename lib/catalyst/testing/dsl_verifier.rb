module Catalyst
  module Testing
    class DslVerifier
      Issue = Struct.new(:model, :location, :message) do
        def to_s = "#{model} #{location}: #{message}"
      end

      SAMPLE_FILTER_VALUES = {
        search: "sample",
        string: "sample",
        date: "2024-01-01 to 2024-01-31",
        range: "1 to 10",
        single_select: "1",
        multi_select: ["1"]
      }.freeze
      FORM_ACTIONS = %w[new edit].freeze
      SELECT_INPUT_TYPES = %i[single_select multi_select radio_button_group checkbox_group].freeze

      attr_reader :issues

      def initialize(ct_model, probe: true, ignore: [])
        @ct_model = ct_model
        @klass = ct_model.ar_model
        @probe = probe
        @ignore = Array(ignore)
        @issues = []
        @klass.define_attribute_methods
        run
      end

      private

      def run
        @ct_model.available_actions.each { |action| verify_action(action) }
        @ct_model.available_fields.each do |action_name, entities|
          verify_entities(action_name.to_s, entities, class_for_action(action_name.to_s))
          verify_unique_columns(action_name.to_s, entities)
        end
        Array(@ct_model.filters).each { |filter| verify_filter("filter", filter) }
        @ct_model.sort_columns.each { |sort| verify_sort(sort) }
        verify_named_scopes("policy_scopes", @ct_model.policy_scopes.map { |scope| scope[:scope_name] } - ["all"])
        verify_named_scopes("default_scopes", @ct_model.default_scopes)
        @issues.reject! { |issue| @ignore.any? { |pattern| pattern === issue.to_s } }
      end

      def verify_action(action)
        location = "action :#{action.name}"
        verify_callable(location, "display_if", action.display_if, 1)
        verify_template(location, action.partial) if action.partial.present?
        verify_template(location, action.layout) if action.layout.present?
        action.filters.to_a.compact.each { |filter| verify_filter("#{location} filter", filter) }
        verify_named_scopes("#{location} scope_list", action.scopes)
        action.steps.each { |step| verify_entities(action.name, step.entities) }
        verify_tab(location, action) if action.action_type.to_s == "tab" && action.child_records.present?
        return unless action.name == "history" && !@klass.method_defined?(:versions)

        add(location, "#{@klass.name} has no #versions (has_paper_trail), so the history page raises; exclude :history from actions")
      end

      def verify_tab(location, action)
        reflection = @klass.reflect_on_association(action.child_records)
        return add(location, "associated_model :#{action.child_records} is not an association of #{@klass.name}") unless reflection
        return unless (target = association_class(location, reflection)) && action.layout_type.to_s == "ct_association_index"
        return if Catalyst::Model.find_by(name: target.name)

        add(location, "#{target.name} has no catalyst block, so the tab cannot list it")
      end

      def verify_entities(action_name, entities, klass = @klass)
        return if klass.nil?

        klass.define_attribute_methods
        Array(entities).each { |entity| verify_entity(action_name, entity, klass) }
      end

      # Columns declared inside an association tab describe the associated model, not this one.
      def class_for_action(action_name)
        action = @ct_model.available_actions.find { |candidate| candidate.name == action_name }
        reflection = action&.child_records.presence && @klass.reflect_on_association(action.child_records)
        return @klass unless reflection

        reflection.klass
      rescue NameError
        nil
      end

      def verify_entity(action_name, entity, klass = @klass)
        location = "#{action_name} #{entity.class.name.demodulize.underscore}"
        case entity
        when Hash
          verify_entity(action_name, entity[:object], klass)
        when Catalyst::Models::Row
          verify_callable(location, "display_if", entity.display_if, 1)
          (entity.sections + entity.row_fields).each { |child| verify_entity(action_name, child, klass) }
        when Catalyst::Models::Section
          verify_callable("#{location} #{entity.section_name.inspect}", "display_if", entity.display_if, 1)
          verify_template("#{location} #{entity.section_name.inspect}", entity.partial, partial: true) if entity.partial.present?
          (entity.section_fields + entity.rows).each { |child| verify_entity(action_name, child, klass) }
        when Catalyst::Models::NestedField
          verify_nested_field(action_name, entity, klass)
        when Catalyst::Models::FormField
          verify_form_field("#{location} :#{entity.field_name}", action_name, entity, klass)
        when Catalyst::Models::Column, Catalyst::Models::Field
          verify_display_field("#{location} #{entity.field_name.inspect}", entity, klass)
        end
      end

      # Manage Columns and saved views identify a column by its field name.
      def verify_unique_columns(action_name, entities)
        columns = Array(entities).grep(Catalyst::Models::Column)
        columns.group_by { |column| column.field_name.to_s }.each_value do |same_name|
          next if same_name.one?

          add("#{action_name} column #{same_name.first.field_name.inspect}",
            "#{same_name.map(&:header).join(", ")} share this field name, so saved views and Manage Columns cannot tell them apart; " \
            "give each its own name, such as a method alias, or pass `ignore:` if their display_if never shows them together")
        end
      end

      def verify_nested_field(action_name, nested, klass)
        location = "#{action_name} nested_form_field :#{nested.field_name}"
        reflection = klass.reflect_on_association(nested.field_name)
        return if reflection.nil? && !FORM_ACTIONS.include?(action_name) && readable?(klass, nested.field_name)
        return add(location, "is not an association of #{klass.name}") unless reflection

        if FORM_ACTIONS.include?(action_name) && !klass.method_defined?(:"#{nested.field_name}_attributes=")
          add(location, "#{klass.name} does not accept_nested_attributes_for :#{nested.field_name}")
        end
        return unless (target = association_class(location, reflection))

        (nested.fields + nested.associated_fields).each { |child| verify_entity(action_name, child, target) }
      end

      def verify_display_field(location, field, klass)
        verify_callable(location, "display_if", field.display_if, 1)
        verify_helper(location, field.helper_method) if field.helper_method.present?
        return if field.field_type.to_s == "custom"
        return verify_association_field(location, field, klass) if field.field_type.to_s == "association"

        add(location, "#{klass.name} has no attribute or method ##{field.field_name}") unless readable?(klass, field.field_name)
      end

      def verify_association_field(location, field, klass)
        reflection = klass.reflect_on_association(field.association_name)
        return add(location, "association :#{field.association_name} does not exist on #{klass.name}") unless reflection
        return if reflection.polymorphic? || field.field_name.is_a?(Array)

        return unless (target = association_class(location, reflection))

        target.define_attribute_methods
        return if readable?(target, field.field_name)

        add(location, "#{target.name} (via :#{field.association_name}) has no attribute or method ##{field.field_name}")
      end

      def verify_form_field(location, action_name, field, klass)
        verify_callable(location, "display_if", field.display_if, 1)
        verify_helper(location, field.helper_method) if field.helper_method.present?
        # Custom action and import forms may post plain params. Disabled fields only need a reader.
        if FORM_ACTIONS.include?(action_name) && !writable?(klass, field.field_name) && !readable?(klass, field.field_name)
          add(location, "#{klass.name} has no attribute or accessor ##{field.field_name}")
        end
        return unless SELECT_INPUT_TYPES.include?(field.input_type.to_sym)
        return if field.helper_method.present? || fetch_configured?(field)
        return if klass.defined_enums.key?(field.field_name.to_s)

        add(location, "#{field.input_type} has no helper_method, fetch_config or enum, so it renders with no options")
      end

      # A proc fetch_config may need a record the verifier does not have, but its
      # presence alone still means the field fetches options remotely.
      def fetch_configured?(field)
        field.fetch_config.present?
      rescue
        field.instance_variable_get(:@fetch_config).present?
      end

      def verify_filter(location, filter)
        location = "#{location} #{filter.db_column_name.inspect}"
        verify_callable(location, "display_if", filter.display_if, 1)
        verify_helper(location, filter.helper_method) if filter.helper_method.present?
        return probe_filter_scope(location, filter) if filter.filter_with.present?

        if filter.filter_type == :search
          verify_search_columns(location, filter)
        elsif !@klass.columns_hash.key?(filter.db_column_name.to_s)
          add(location, "#{@klass.table_name}.#{filter.db_column_name} is not a column, and the filter has no filter_with scope")
        elsif %i[single_select multi_select].include?(filter.filter_type) && !filter.helper_method && !fetch_configured?(filter) &&
            !@klass.defined_enums.key?(filter.db_column_name.to_s) && @ct_model.state_machine_states(filter.db_column_name).nil?
          add(location, "#{filter.filter_type} filter has no helper_method, fetch_config, enum or state machine to list options from")
        end
      end

      def verify_search_columns(location, filter)
        filter.db_column_name.each do |column|
          if column.is_a?(Hash)
            column.each { |association, columns| verify_search_association(location, association, columns) }
          elsif !@klass.columns_hash.key?(column.to_s)
            add(location, "#{@klass.table_name}.#{column} is not a column")
          end
        end
      end

      def verify_search_association(location, association, columns)
        reflection = @klass.reflect_on_association(association)
        return add(location, "association :#{association} does not exist on #{@klass.name}") unless reflection

        return unless (target = association_class(location, reflection))

        missing = Array(columns).map(&:to_s) - target.column_names
        add(location, "#{target.table_name} has no column(s) #{missing.join(", ")}") if missing.any?
      end

      # Rails does not expose a scope's lambda, so the only way to check its arity is to call it.
      def probe_filter_scope(location, filter)
        scope = filter.filter_with
        return add(location, "filter_with :#{scope} is not a scope or class method of #{@klass.name}") unless @klass.respond_to?(scope)
        return unless @probe

        run_query(location, "filter_with :#{scope}") { @klass.all.public_send(scope, SAMPLE_FILTER_VALUES.fetch(filter.filter_type)) }
      end

      def verify_sort(sort)
        location = "sort :#{sort.column}"
        verify_callable(location, "display_if", sort.display_if, 1) if sort.display_if
        if sort.sort_with.present?
          add(location, "sort_with :#{sort.sort_with} is not a scope or class method of #{@klass.name}") unless @klass.respond_to?(sort.sort_with)
          return
        end
        column = sort.column.to_s
        return if @klass.columns_hash.key?(column) || column.include?(".") || column.include?("->")

        add(location, "#{@klass.table_name}.#{column} is not a column, and the sort has no sort_with scope")
      end

      def verify_named_scopes(location, scopes)
        Array(scopes).each do |scope|
          name = scope.is_a?(Hash) ? (scope[:scope_name] || scope[:name]) : scope
          next if name.blank?
          next add(location, ":#{name} is not a scope or class method of #{@klass.name}") unless @klass.respond_to?(name)

          run_query(location, ":#{name}") { @klass.all.public_send(name) } if @probe
        end
      end

      def run_query(location, description)
        relation = yield
        relation.limit(1).load if relation.is_a?(ActiveRecord::Relation)
      rescue ArgumentError, ActiveRecord::StatementInvalid, NameError => e
        add(location, "#{description} raised #{e.class}: #{e.message.lines.first.strip}")
      end

      def verify_callable(location, name, callable, expected_args)
        return if callable.nil?
        return add(location, "#{name} must be a lambda, got #{callable.class}") unless callable.respond_to?(:call)
        return unless callable.is_a?(Proc) && callable.lambda?

        required = callable.arity.negative? ? -callable.arity - 1 : callable.arity
        accepts = callable.arity.negative? || callable.arity == expected_args
        return if accepts && required <= expected_args

        add(location, "#{name} lambda takes #{callable.arity} argument(s), Catalyst calls it with #{expected_args}")
      end

      def verify_helper(location, helper_name)
        return if helpers.method_defined?(helper_name) || helpers.private_method_defined?(helper_name)

        add(location, "helper_method :#{helper_name} is not defined in any helper available to Catalyst views")
      end

      def verify_template(location, path, partial: false)
        name = path.to_s.delete_prefix("/")
        return if lookup_context.exists?(name, [], true) || (!partial && lookup_context.exists?(name, [], false))

        add(location, "template #{path.inspect} was not found in the app's or Catalyst's views")
      end

      def association_class(location, reflection)
        reflection.klass
      rescue NameError => e
        add(location, "association :#{reflection.name} points at a missing class (#{e.message.lines.first.strip})")
        nil
      end

      def readable?(klass, name)
        return false unless name.is_a?(Symbol) || name.is_a?(String)

        klass.method_defined?(name) || klass.private_method_defined?(name) || klass.attribute_names.include?(name.to_s)
      end

      def writable?(klass, name)
        klass.method_defined?(:"#{name}=") || klass.attribute_names.include?(name.to_s)
      end

      def helpers
        @helpers ||= controller_class._helpers
      end

      def lookup_context
        @lookup_context ||= ActionView::LookupContext.new(controller_class.view_paths)
      end

      def controller_class
        "Catalyst::#{@ct_model.constant_name}Controller".safe_constantize || Catalyst::ResourceController
      end

      def add(location, message)
        @issues << Issue.new(@ct_model.name, location, message)
      end
    end
  end
end
