module Catalyst
  # The options a select-like field offers: its helper_method's result, else its fixed collection, else the
  # attribute's enum keys. Forms, the MCP tools and inline edit share this order so they offer the same options.
  # Callers invoke helper_method themselves, as views and the MCP tools reach custom helpers differently.
  module FieldOptions
    def self.resolve(record, field_name, collection: nil, helper_method: nil)
      return yield(helper_method) if helper_method.present?
      return collection unless collection.nil?

      enum = record.class.defined_enums[field_name.to_s]
      enum&.keys&.map { |key| [key.titleize, key] }
    end
  end
end
