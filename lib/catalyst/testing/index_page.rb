require "catalyst/testing/listing"

module Catalyst
  module Testing
    # What an index page lists.
    class IndexPage
      include Listing

      attr_reader :ct_model, :response

      def initialize(ct_model, response)
        @ct_model = ct_model
        @response = response
      end

      def listed_model = ct_model

      def declared_column!(name)
        declared = Array(ct_model.available_fields["index"]).filter_map { |field| field.try(:field_name)&.to_s }
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, Dsl.unknown(ct_model, "index column", name, declared)
      end
    end
  end
end
