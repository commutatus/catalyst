module Catalyst
  module Models
    module Utils
      # Shared by the DSL containers that hold fields (Section and Row): builds
      # Field and FormField objects with the page's model as their default
      # ar_model, so each container doesn't repeat that setup.
      module FieldDsl
        private

        def build_field(field_name, options = {})
          Catalyst::Models::Field.new(field_name, with_ar_model(options))
        end

        def build_form_field(field_name, options = {}, &)
          options = with_ar_model(options)
          Catalyst::Models::FormField.new(field_name, options[:input_type], options, &)
        end

        def with_ar_model(options)
          options[:ar_model] = @ct_model&.ar_model unless options.key?(:ar_model)
          options
        end
      end
    end
  end
end
