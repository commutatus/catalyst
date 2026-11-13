module CmAdmin
  module Models
    module Utils
      module Helpers
        extend ActiveSupport::Concern

        # Returns the humanized value of the field.
        def humanized_field_value(name, capitalize: false)
          name.to_s.humanize(capitalize:)
        end

        def default_field_name_transformations(label)
          label.to_s.gsub(/\b(id|url)\b/i, &:upcase)
        end

        def normalize_fetch_config(config)
          {
            model: config.fetch(:model).to_s,
            scope_name: config.fetch(:scope_name).to_s,
            dependent_fields: Array(config[:dependent_fields]).map(&:to_s),
            title: (config[:title].presence || :cm_display_name).to_s,
            value: (config[:value].presence || :id).to_s
          }
        end
      end
    end
  end
end
