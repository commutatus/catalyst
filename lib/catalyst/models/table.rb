module Catalyst
  module Models
    # A dashboard table widget: a list view with a title, declared inside a
    # dashboard section with `table`.
    #
    # Its rows come from either
    # - `source:`, a lambda returning a relation or an array (of records or hashes),
    #   which the view sorts and pages like any other; or
    # - the host method named by the first argument, called on the dashboard's
    #   filtered records with (policy-scoped records, dashboard filters, sort params).
    #   That method builds and sorts the rows itself, and exports call it again.
    #
    # @example Rows from a lambda, sorted in memory
    #   table :top_customers, source: -> { RevenueReport.top_customers } do
    #     column :name
    #     column :total, field_type: :money
    #     sort column: 'total', default: true, default_direction: 'desc'
    #     paginate 10
    #   end
    class Table < Views::Base
      attr_accessor :source_method, :table_id, :associated_model_name, :display_if, :parent_action_name, :title,
        :description, :ar_model

      alias_method :default_scopes, :scopes
      alias_method :default_scopes=, :scopes=

      def initialize(source_method, parent_action_name, options = {}, &)
        @source_method = source_method
        @parent_action_name = parent_action_name
        @ar_model = nil
        super(name: source_method.to_s, per_page: 20)
        set_default_values

        options.each do |key, value|
          send(:"#{key}=", value) if respond_to?(:"#{key}=")
        end

        instance_eval(&) if block_given?
      end

      def set_default_values
        @display_if ||= ->(_obj) { true }
        @title ||= "#{@source_method.to_s.titleize} Table"
        @table_id = "widget_table_#{"#{@parent_action_name}_#{@source_method}".parameterize.underscore}"
      end

      def column(column_name, options = {})
        options[:ar_model] = ar_model if ar_model.present? && !options.key?(:ar_model)
        super
      end

      attr_reader :sort_columns

      def sorts_rows?
        source.present?
      end

      # Exports re-run the host method; a lambda-sourced table has none to call.
      def exportable?
        source.nil?
      end

      # dashboard_records: the dashboard's filtered relation the host method is called on.
      # filters / sort_params: the dashboard filters and sort params scoped to this table.
      def load(params:, context: Views::Context.new, dashboard_records: nil, filters: {}, sort_params: {})
        return super(params:, context:) if source

        table_model = (associated_model_name || dashboard_records.name).constantize
        policy_scoped = Catalyst::Authorization.policy_scope(table_model.name, :index, table_model)
        records = dashboard_records.public_send(source_method, policy_scoped, filters, sort_params)
        super(params:, context:, records:)
      end
    end
  end
end
