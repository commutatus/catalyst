module CmAdmin
  module Utilities
    module DisplayNameHelper
      DISPLAY_NAME_KEYS = %i[cm_display_name name].freeze

      extend self

      def display_name(ar_model)
        # Handle ActionText::Attachment objects
        if ar_model.respond_to?(:attachable)
          ar_model = ar_model.attachable
          # Handle deleted records where attachable returns a Class
          return ar_model.to_s if ar_model.is_a?(Class)
        end

        find_display_label(ar_model) || fallback_label(ar_model)
      end

      def find_display_label(ar_model)
        DISPLAY_NAME_KEYS.lazy.filter_map { |method| ar_model.try(method) }.first.presence
      end

      def fallback_label(ar_model)
        "#{ar_model.class.name.titleize} ##{ar_model.id}"
      end

      def fetch_model_record(model_object, id)
        return model_object.friendly.find(id) if model_object.respond_to?(:friendly)

        model_object.find(id)
      rescue StandardError
        nil
      end

      def action(action_name)
        case action_name.to_sym
        when :update then :edit
        when :create then :new
        when :import_form then :import
        else action_name.to_sym
        end
      end

      def boolean_or_enum?(model, key, value)
        value.in?([true, false]) || model.class.defined_enums.key?(key)
      end

      def association_key?(model, key)
        return false unless key.end_with?('_id') || key == 'id'

        association_name = key.delete_suffix('_id').presence || key
        model.respond_to?(key) && model.respond_to?(association_name)
      end

      def format_association_label(model, key, value)
        return '-' if value.blank?

        association_name = key.delete_suffix('_id').presence || key
        association_reflection = model.class.reflect_on_association(association_name)
        return value.to_s if association_reflection.nil?

        association_class = association_reflection.class_name.safe_constantize
        return value.to_s if association_class.nil?

        historical_record = association_class.find_by(id: value)
        return value.to_s if historical_record.nil?

        find_display_label(historical_record) || fallback_label(historical_record)
      end

      def extract_blob_from_sgid(sgid)
        attachable = ActionText::Attachable.from_attachable_sgid(sgid)
        attachable if attachable.is_a?(ActiveStorage::Blob)
      rescue StandardError => e
        Rails.logger.debug "Error extracting blob from sgid: #{e.message}"
        nil
      end

      def format_history_values(ar_object, key, value)
        if value.is_a?(ActiveSupport::TimeWithZone)
          value.strftime("%B %d, %Y, %I:%M %p %Z")
        elsif boolean_or_enum?(ar_object, key, value)
          value.to_s.titleize
        elsif association_key?(ar_object, key)
          format_association_label(ar_object, key, value)
        else
          value.presence || '-'
        end
      end
    end
  end
end
