module CmAdmin
  module Models
    class FetchConfig
      PURPOSE = :cm_admin_fetch_config
      RESULTS_LIMIT = 10

      attr_reader :model, :scope_name, :dependent_fields, :title_method, :value_method

      def initialize(config)
        config = config.symbolize_keys
        @model = config.fetch(:model).to_s
        @scope_name = config.fetch(:scope_name).to_s
        @dependent_fields = Array(config[:dependent_fields]).map(&:to_s)
        @title_method = (config[:title_method].presence || :cm_display_name).to_s
        @value_method = (config[:value_method].presence || :id).to_s
        @object_class = config[:object_class].presence
        @object_id = config[:object_id].presence
      end

      def self.from_signed(token)
        payload = Rails.application.message_verifier(PURPOSE).verified(token)
        new(payload.symbolize_keys) if payload.is_a?(Hash)
      end

      def self.resolve(config, context = nil)
        config = config.call(context) if config.respond_to?(:call)
        return if config.nil?

        config.is_a?(self) ? config : new(config)
      end

      def signed_payload
        Rails.application.message_verifier(PURPOSE).generate(to_h)
      end

      def to_h
        {
          model:, scope_name:, dependent_fields:, title_method:, value_method:,
          object_class: @object_class, object_id: @object_id
        }.compact
      end

      def with_object(record)
        self.class.new(to_h.merge(object_class: record.class.name, object_id: record.id))
      end

      def fetch_results(search:, params:)
        records = ar_model.public_send(scope_name, search: search.to_s, **dependent_values(params))
        records.is_a?(ActiveRecord::Relation) ? records.limit(RESULTS_LIMIT) : records.first(RESULTS_LIMIT)
      end

      def option_pairs(records)
        records.map { |record| [record.public_send(title_method), record.public_send(value_method)] }
      end

      def selected_option_pairs(selected)
        return [] if selected.blank?
        return unless value_column?

        option_pairs(ar_model.where(value_method => selected))
      end

      private

      def ar_model
        model.constantize
      end

      def value_column?
        ar_model.column_names.include?(value_method)
      end

      def dependent_values(params)
        values = dependent_fields.to_h { |field| [field.tr(".", "_").to_sym, params[field].presence] }
        values[:object_class] = @object_class if @object_class.present?
        values[:object_id] = @object_id if @object_id.present?
        values
      end
    end
  end
end
