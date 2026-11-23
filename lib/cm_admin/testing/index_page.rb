require "nokogiri"
require "cm_admin/testing/paths"

module CmAdmin
  module Testing
    # What a table of records shows in the HTML the server sent: the first page only, before any JavaScript runs.
    class IndexPage
      ROW_SELECTOR = "tr[data-ct-entity-id]".freeze

      attr_reader :cm_model, :response

      def initialize(cm_model, response, action_name: "index")
        @cm_model = cm_model
        @response = response
        @action_name = action_name.to_s
      end

      def document = @document ||= Nokogiri::HTML5(response.body)

      def record_ids = rows.map { |row| row["data-ct-entity-id"] }

      def listed?(record) = record_ids.include?(record_id(record))

      def total_count
        text = document.at_css(".table-total-count")&.text.to_s
        text[/[\d,]+/]&.delete(",")&.to_i || raise(ArgumentError, "The response has no record count: #{summary}")
      end

      def column_names
        document.css("table.index-table thead th[data-ct-field-name]").map { |header| header["data-ct-field-name"] }
      end

      def hidden_column_names
        document.css("table.index-table thead th.d-none[data-ct-field-name]").map { |header| header["data-ct-field-name"] }
      end

      def visible_column_names = column_names - hidden_column_names

      def declared_column!(name)
        declared = Array(cm_model.available_fields[@action_name]).filter_map { |field| field.try(:field_name)&.to_s }
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, Dsl.unknown(cm_model, "#{@action_name} column", name, declared)
      end

      def cell_text(record, column)
        row = rows.find { |candidate| candidate["data-ct-entity-id"] == record_id(record) }
        row&.at_css("td[data-ct-field-name='#{column}']")&.text&.squish
      end

      def summary = "#{response.status} response listing #{record_ids.size} record(s): #{record_ids.join(", ").presence || "none"}"

      def denied? = response.redirect? && response.location.to_s.include?(Paths.access_denied)

      def record_id(record) = (record.respond_to?(:id) ? record.id : record).to_s

      private

      def rows = document.css(ROW_SELECTOR)
    end
  end
end
