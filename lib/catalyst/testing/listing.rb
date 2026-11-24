require "nokogiri"
require "catalyst/testing/paths"

module Catalyst
  module Testing
    # Reads a list of records from the HTML the server sent: the first page only, before any JavaScript runs.
    # Rows are table rows or index cards; the including class provides #response and #listed_model,
    # the catalyst model of the rows.
    module Listing
      ROW_SELECTOR = "[data-ct-entity-id]".freeze

      def document = @document ||= Nokogiri::HTML5(response.body)

      def record_ids = rows.map { |row| row["data-ct-entity-id"] }

      def listed?(record) = record_ids.include?(record_id(record))

      def total_count
        text = document.at_css(".table-total-count")&.text.to_s
        text[/[\d,]+/]&.delete(",")&.to_i || raise(ArgumentError, "The response has no record count: #{summary}")
      end

      def column_names
        document.css("table.index-table thead th[data-ct-field-name], .item-card [data-ct-field-name]")
          .map { |header| header["data-ct-field-name"] }.uniq
      end

      def hidden_column_names
        document.css("table.index-table thead th.d-none[data-ct-field-name]").map { |header| header["data-ct-field-name"] }
      end

      def visible_column_names = column_names - hidden_column_names

      def cell_text(record, column)
        row = rows.find { |candidate| candidate["data-ct-entity-id"] == record_id(record) }
        row&.at_css("[data-ct-field-name='#{column}']")&.text&.squish
      end

      def summary = "#{response.status} response listing #{record_ids.size} record(s): #{record_ids.join(", ").presence || "none"}"

      def denied? = response.redirect? && response.location.to_s.include?(Paths.access_denied)

      def record_id(record) = (record.respond_to?(:id) ? record.id : record).to_s

      private

      def rows = document.css(ROW_SELECTOR)
    end
  end
end
