require "roo"
require "csv"
require "tempfile"

module Catalyst
  class BaseImporter
    class InvalidHeaderError < StandardError; end

    InvalidRow = Struct.new(:line_number, :identifier, :errors)

    CSV_ENCODING = "UTF-8".freeze

    attr_reader :file_import, :invalid_rows, :row_count, :success_count

    class << self
      def required_headers(*headers)
        @required_headers = headers.flatten.map(&:to_s) if headers.any?
        @required_headers ||= []
      end

      def use_transaction?
        false
      end
    end

    def initialize(file_import:)
      @file_import = file_import
      @invalid_rows = []
      @row_count = 0
      @success_count = 0
      @valid_header = true
      ::Current.user = file_import.added_by if defined?(::Current) && ::Current.respond_to?(:user=)
    end

    def run!
      if self.class.use_transaction?
        run_import_in_transaction
      else
        run_import
      end
    rescue InvalidHeaderError => e
      @valid_header = false
      report_error(1, "invalid_header", e.message)
    rescue ImportLimits::ExceededError => e
      report_error(1, "limit_exceeded", e.message)
    rescue NotImplementedError => e
      report_error(1, "not_implemented", e.message)
    rescue => e
      report_error(1, "general_error", e.message)
    end

    def import_status
      return :failed if !@valid_header || @row_count.zero? || @success_count.zero?
      return :success if invalid_rows.empty?

      :partial_success
    end

    private

    def process_row(row, line_number)
      raise NotImplementedError, "#{self.class.name} must implement #process_row(row, line_number)"
    end

    def process_row_safely(row, line_number)
      process_row(row, line_number)
    rescue => e
      report_error(line_number, identifier_for(row), e.message)
    end

    def run_import
      each_row do |row, line_number|
        row = sanitize_row(row)
        next if row.each_value.all?(&:blank?)

        @row_count += 1

        if process_row_safely(row, line_number)
          @success_count += 1
        elsif self.class.use_transaction?
          raise ActiveRecord::Rollback
        end
      end
    end

    def run_import_in_transaction
      committed = false
      ActiveRecord::Base.transaction do
        run_import
        committed = true
      end
    ensure
      @success_count = 0 unless committed
    end

    def report_error(line_number, identifier, errors)
      invalid_rows << InvalidRow.new(line_number:, identifier:, errors:)
      nil
    end

    def identifier_for(_row)
      "-"
    end

    def each_row(&block)
      with_downloaded_file do |path, extension|
        (extension == :csv) ? each_csv_row(path, &block) : each_excel_row(path, extension, &block)
      end
    end

    def with_downloaded_file
      content = file_import.import_file.download
      extension = detect_extension(content)
      Tempfile.create(["catalyst_import_#{file_import.id}", ".#{extension}"], binmode: true) do |tempfile|
        tempfile.write((extension == :csv) ? normalize_to_utf8(content) : content)
        tempfile.flush
        yield tempfile.path, extension
      end
    end

    def detect_extension(content)
      return :xlsx if content.start_with?("PK\x03\x04".b)
      return :xls if content.start_with?("\xD0\xCF\x11\xE0".b)

      :csv
    end

    def each_csv_row(path)
      col_sep = detect_delimiter(path)
      validate_headers!(csv_headers(path, col_sep))
      CSV.foreach(path, headers: true, col_sep:, encoding: CSV_ENCODING).with_index(2) do |row, line_number|
        yield row.to_h.transform_keys(&:to_s), line_number
      end
    end

    def each_excel_row(path, extension, &)
      ImportLimits.check_uncompressed_size!(path) if extension == :xlsx
      workbook = Roo::Spreadsheet.open(path, extension:)
      if extension == :xlsx && workbook.respond_to?(:each_row_streaming)
        each_xlsx_streaming_row(workbook, &)
      else
        each_legacy_excel_row(workbook, &)
      end
    end

    def each_xlsx_streaming_row(workbook)
      workbook.sheet(0)
      headers = nil
      workbook.each_row_streaming(pad_cells: true).with_index(1) do |cells, line_number|
        values = cells.map { |cell| cell_value(cell) }
        if line_number == 1
          headers = values
          validate_headers!(headers)
          next
        end
        yield headers.zip(values).to_h, line_number
      end
    end

    def each_legacy_excel_row(workbook)
      sheet = workbook.sheet(0)
      headers = sheet.row(1).map { |cell| cell_value(cell) }
      validate_headers!(headers)
      (2..sheet.last_row.to_i).each do |line_number|
        values = sheet.row(line_number).map { |cell| cell_value(cell) }
        yield headers.zip(values).to_h, line_number
      end
    end

    def csv_headers(path, col_sep)
      CSV.parse_line(csv_first_line(path), col_sep:).to_a.map(&:to_s)
    end

    def detect_delimiter(path)
      csv_first_line(path).include?("\t") ? "\t" : ","
    end

    def csv_first_line(path)
      File.open(path, "r:#{CSV_ENCODING}", &:gets).to_s
    end

    def normalize_to_utf8(content)
      content.dup.force_encoding("UTF-8").delete_prefix("\uFEFF").scrub do |bytes|
        bytes.force_encoding("Windows-1252").encode("UTF-8", invalid: :replace, undef: :replace, replace: "")
      end
    end

    def cell_value(cell)
      cell.respond_to?(:value) ? cell.value.to_s : cell.to_s
    end

    def validate_headers!(headers)
      missing = self.class.required_headers - headers
      raise InvalidHeaderError, "Missing required header(s): #{missing.join(", ")}" if missing.any?
    end

    def sanitize_column_value(value)
      value&.strip.presence
    end

    def sanitize_row(row)
      row = row.to_h.with_indifferent_access
      row.each do |key, value|
        row[key] = sanitize_column_value(value)
      end
      row
    end
  end
end
