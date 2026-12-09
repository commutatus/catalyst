# frozen_string_literal: true

module Catalyst
  # Extra email recipients must already be users of the app, so record data can't be mailed outside it.
  module Recipients
    module_function

    def parse(value)
      list = value.is_a?(Array) ? value : value.to_s.split(/[\s,;]+/)
      list.map { |email| email.to_s.strip.downcase }.compact_blank.uniq
    end

    def unknown(emails)
      return [] if emails.empty?

      emails - ::Catalyst.config.user_class.where("LOWER(email) IN (?)", emails).pluck(:email).map(&:downcase)
    end
  end
end
