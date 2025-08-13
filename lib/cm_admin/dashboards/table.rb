# frozen_string_literal: true

require 'cm_admin/models/column'

module CmAdmin
  module Dashboards
    class Table
      attr_accessor :field_name, :display_if, :html_attrs, :field_type, :col_size, :precision, :available_fields, :display_name

      def initialize(field_name, attributes = {}, &block)
        @available_fields = []
        @field_name = field_name
        set_default_values
        assign_attributes(attributes)
        instance_eval(&block)
      end

      def column(field_name, options = {})
        @available_fields ||= []
        @available_fields << CmAdmin::Models::Column.new(field_name, options)
      end

      def render(ar_object)
        { partial: 'cm_admin/main/dashboard_table', locals: { ar_object: ar_object, table: self } }
      end

      private

      def assign_attributes(attributes)
        attributes.each do |key, value|
          setter = "#{key}="
          send(setter, value) if respond_to?(setter)
        end
      end

      def set_default_values
        self.display_if = ->(_arg) { true }
        self.col_size = 6
        self.html_attrs = {}
        self.display_name = @field_name.to_s.titleize
      end
    end
  end
end
