module Catalyst
  module UI
    module NestedFormTable
      # One row of a nested form table: the action cells (drag handle, delete,
      # clone) and the serial number cell, followed by the field cells passed as
      # the block. It renders a cell for every action column the table has, so
      # rows stay aligned with the header even when a row may not use an action.
      #
      # form:           form builder for the nested record
      # table_name:     association name, read by the clone action
      # action_columns: actions the table has a column for (subset of ACTIONS)
      # allowed:        actions this row may use
      # serial_numbers: render the "Sl No." cell
      module Row
        class Component < Catalyst::ApplicationComponent
          ACTIONS = %i[position delete clone].freeze

          def initialize(form:, table_name:, action_columns: [], allowed: [], serial_numbers: false)
            @form = form
            @table_name = table_name
            @action_columns = action_columns.each { |action| validate_inclusion!(:action_columns, action, ACTIONS) }
            @allowed = allowed
            @serial_numbers = serial_numbers
          end

          def column?(action)
            @action_columns.include?(action)
          end

          def allowed?(action)
            @allowed.include?(action)
          end

          def serial_numbers?
            @serial_numbers
          end

          def record
            @form.object
          end
        end
      end
    end
  end
end
