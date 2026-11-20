# ActiveSupport's capture_error_reports only exists from Rails 8.1; the suite also runs on 8.0.
module ErrorReportingHelpers
  Report = Struct.new(:error, :handled, :severity, :context, :source)

  class Collector
    attr_reader :reports

    def initialize
      @reports = []
    end

    def report(error, handled:, severity:, context:, source:, **)
      @reports << Report.new(error:, handled:, severity:, context:, source:)
    end
  end

  def capture_error_reports
    collector = Collector.new
    Rails.error.subscribe(collector)
    yield
    collector.reports
  ensure
    Rails.error.unsubscribe(collector)
  end
end
