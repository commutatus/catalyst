require "nokogiri"
require "cm_admin/testing/paths"

module CmAdmin
  module Testing
    # Reads a table of records from the HTML the server sent: the first page only, before any JavaScript runs.
    # The including class provides #response and #listed_model, the cm_admin model of the rows.
    module Listing
      ROW_SELECTOR = "tr.body-row[id^='row-']".freeze

      def document = @document ||= Nokogiri::HTML5(response.body)

      def record_ids = rows.map { |row| row["id"].delete_prefix("row-") }

      def listed?(record) = record_ids.include?(record_id(record))

      def total_count
        text = document.at_css(".table-total-count")&.text.to_s
        text[/[\d,]+/]&.delete(",")&.to_i || raise(ArgumentError, "The response has no record count: #{summary}")
      end

      def column_names
        document.css("table.index-table thead th[data-column-name]").map { |header| header["data-column-name"] }
      end

      def hidden_column_names
        document.css("table.index-table thead th.d-none[data-column-name]").map { |header| header["data-column-name"] }
      end

      def visible_column_names = column_names - hidden_column_names

      def cell_text(record, column)
        row = rows.find { |candidate| candidate["id"] == "row-#{record_id(record)}" }
        row&.at_css("td[data-column-name='#{column}']")&.text&.squish
      end

      def summary = "#{response.status} response listing #{record_ids.size} record(s): #{record_ids.join(", ").presence || "none"}"

      def denied? = response.redirect? && response.location.to_s.include?(Paths.access_denied)

      def record_id(record) = (record.respond_to?(:id) ? record.id : record).to_s

      private

      def rows = document.css(ROW_SELECTOR)
    end
  end
end
