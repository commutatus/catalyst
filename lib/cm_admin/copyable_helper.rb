module CmAdmin
  module CopyableHelper
    COPYABLE_FIELD_TYPES = %w[
      string text integer decimal 
      link link_to_phone link_to_email
    ].freeze

    def copyable_by_default?(field_type)
      COPYABLE_FIELD_TYPES.include?(field_type.to_s)
    end

    def has_content_to_copy?(value)
      value.present? && !value.to_s.strip.empty?
    end
  end
end
