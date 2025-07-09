module CmAdmin
  module Models
    class Importer
      attr_accessor :class_name, :importer_type, :sample_file_path, :route_type, :display_if

      VALID_IMPORTER_TYPES = %i[csv_importer custom_importer]

      def initialize(class_name:, route_type:, display_if:, importer_type: :csv_importer, sample_file_path: nil)
        unless VALID_IMPORTER_TYPES.include?(importer_type.to_sym)
          raise ArgumentError,
                "Kindly select a valid importer type like #{VALID_IMPORTER_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{importer_type}"
        end

        @class_name = class_name
        @importer_type = importer_type
        @sample_file_path = sample_file_path
        @route_type = route_type
        @display_if = display_if || ->(arg) { true }
      end
    end
  end
end
