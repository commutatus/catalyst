module Catalyst
  module Models
    class Importer
      attr_accessor :class_name, :importer_type, :sample_file_path, :route_type, :display_if, :page_configuration, :acceptable_format

      VALID_IMPORTER_TYPES = %i[default_importer custom_importer].freeze
      DEFAULT_ACCEPTABLE_FORMAT = ".csv,.xlsx"

      def initialize(class_name:, route_type:, display_if:, importer_type: :default_importer,
        sample_file_path: nil, acceptable_format: DEFAULT_ACCEPTABLE_FORMAT, page_configuration: {})
        if VALID_IMPORTER_TYPES.exclude?(importer_type.to_sym)
          raise ArgumentError,
            "Kindly select a valid importer type like " \
            "#{VALID_IMPORTER_TYPES.sort.to_sentence(last_word_connector: ", or ")} instead of #{importer_type}"
        end

        @class_name = class_name
        @importer_type = importer_type
        @sample_file_path = sample_file_path
        @route_type = route_type
        @display_if = display_if || ->(_) { true }
        @page_configuration = page_configuration
        @acceptable_format = normalize_acceptable_format(acceptable_format)
      end

      private

      def normalize_acceptable_format(value)
        Array(value).flat_map { |format| format.to_s.split(",") }.map(&:strip).reject(&:blank?)
      end
    end
  end
end
