module Catalyst
  module Workflows
    # What steps share during one run: the rows a query found and whether a condition stopped the run.
    class Context
      Row = Struct.new(:values, :url)

      attr_reader :ct_model, :owner, :workflow_name, :zone, :now, :deliveries, :halt_reason
      attr_accessor :rows, :columns, :total_count

      def initialize(ct_model:, owner:, workflow_name:, time_zone:, preview: false, now: Time.current)
        @ct_model = ct_model
        @owner = owner
        @workflow_name = workflow_name
        @zone = ActiveSupport::TimeZone[time_zone] || Time.zone
        @now = now.in_time_zone(@zone)
        @preview = preview
        @rows = []
        @columns = {}
        @total_count = 0
        @deliveries = []
      end

      def preview? = @preview

      def halt!(reason) = @halt_reason = reason

      def halted? = @halt_reason.present?

      def summary
        return "Skipped: #{halt_reason}" if halted?

        "#{total_count} #{ct_model.name.pluralize(total_count)} found, #{deliveries.size} delivered"
      end
    end
  end
end
