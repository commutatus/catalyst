module CmAdmin
  module Models
    class Importer
      attr_accessor :class_name, :importer_type, :sample_file_path, :route_type, :display_if, :page_configuration, :acceptable_format

      VALID_IMPORTER_TYPES = %i[csv_importer custom_importer].freeze

      def initialize(class_name:, route_type:, display_if:, importer_type: :csv_importer,
                     sample_file_path: nil, acceptable_format: [], page_configuration: {})
        if VALID_IMPORTER_TYPES.exclude?(importer_type.to_sym)
          raise ArgumentError,
                "Kindly select a valid importer type like #{VALID_IMPORTER_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{importer_type}"
        end

        @class_name = class_name
        @importer_type = importer_type
        @sample_file_path = sample_file_path
        @route_type = route_type
        @display_if = display_if || ->(_arg) { true }
        @page_configuration = page_configuration
        @acceptable_format = acceptable_format&.split(',').map(&:strip)
      end
    end
  end
end
