require "zip"

module Catalyst
  # Checks import files against Catalyst.config.import_limits. A nil limit is not checked.
  module ImportLimits
    class ExceededError < StandardError; end

    class << self
      def [](name) = Catalyst.config.import_limits[name]

      # Reads only the zip's directory. rubyzip stops extracting an entry that is larger than it declares.
      def check_uncompressed_size!(path)
        limit = self[:max_uncompressed_size]
        return unless limit

        size = Zip::File.open(path) { |zip| zip.sum(&:size) }
        return if size <= limit

        raise ExceededError, "File is too large once unzipped (maximum is #{ActiveSupport::NumberHelper.number_to_human_size(limit)})"
      end

      def check_row_count!(count)
        limit = self[:max_rows]
        return unless limit && count > limit

        raise ExceededError, "File has too many rows (maximum is #{ActiveSupport::NumberHelper.number_to_delimited(limit)})"
      end
    end
  end
end
