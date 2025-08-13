require 'cm_admin/dashboards/metric'
require 'cm_admin/dashboards/chart'
require 'cm_admin/dashboards/table'
require 'cm_admin/dashboards/summary'
require 'cm_admin/dashboards/change_over_period'

module CmAdmin
  module Models
    class Box
      attr_accessor :name, :display_if, :current_action, :cm_model, :col_size, :html_attrs, :partial
      attr_reader :elements

      def initialize(name, current_action, cm_model, display_if, html_attrs, col_size, partial, &block)
        @name = name
        @display_if = display_if || ->(_arg) { true }
        @current_action = current_action
        @cm_model = cm_model
        @col_size = col_size
        @html_attrs = html_attrs
        @partial = partial
        @elements = []
        instance_eval(&block)
      end

      def metric(field_name, **options)
        @elements << CmAdmin::Dashboards::Metric.new(field_name, options)
      end

      def chart(chart_name, **options)
        @elements << CmAdmin::Dashboards::Chart.new(chart_name, options)
      end

      def table(table_name, **options, &block)
        @elements << CmAdmin::Dashboards::Table.new(table_name, options, &block)
      end

      def summary(summary_name, **options)
        @elements << CmAdmin::Dashboards::Summary.new(summary_name, options)
      end

      def change_over_period(change_over_period_name, **options)
        @elements << CmAdmin::Dashboards::ChangeOverPeriod.new(change_over_period_name, options)
      end
    end
  end
end
