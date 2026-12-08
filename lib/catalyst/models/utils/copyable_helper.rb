module Catalyst
  module Models
    module Utils
      module CopyableHelper
        DEFAULT_COPYABLE_FIELD_TYPES = %w[link link_to_phone link_to_email].freeze

        def copyable_by_default?(field_type)
          DEFAULT_COPYABLE_FIELD_TYPES.include?(field_type.to_s)
        end

        def content_to_copy?(value)
          value.present? && value.to_s.strip.present?
        end
      end
    end
  end
end
