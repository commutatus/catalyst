module Catalyst
  module Models
    class FetchConfig
      PURPOSE = :catalyst_fetch_config
      RESULTS_LIMIT = 10
      TOKEN_EXPIRY = 1.day

      attr_reader :model, :scope_name, :dependent_fields, :title_method, :value_method, :override_search

      def initialize(config)
        config = config.symbolize_keys
        @model = config.fetch(:model).to_s
        @scope_name = config[:scope_name].to_s.presence || "all"
        @dependent_fields = Array(config[:dependent_fields]).map(&:to_s)
        @title_method = (config[:title_method].presence || :ct_display_name).to_s
        @value_method = (config[:value_method].presence || :id).to_s
        @override_search = ActiveModel::Type::Boolean.new.cast(config[:override_search]) || false
        @object_class = config[:object_class].presence
        @object_id = config[:object_id].presence
      end

      def self.from_signed(token)
        payload = Rails.application.message_verifier(PURPOSE).verified(token)
        return unless payload.is_a?(Hash)

        payload = payload.symbolize_keys
        new(payload.except(:user)) if payload.key?(:user) && payload[:user] == user_key
      end

      def self.user_key
        user = ::Current.user
        "#{user.class.name}:#{user.id}" if user
      end

      def self.resolve(config, context = nil)
        config = config.call(context) if config.respond_to?(:call)
        return if config.nil?

        config.is_a?(self) ? config : new(config)
      end

      def signed_payload
        Rails.application.message_verifier(PURPOSE).generate(to_h.merge(user: self.class.user_key), expires_in: TOKEN_EXPIRY)
      end

      def to_h
        {
          model:, scope_name:, dependent_fields:, title_method:, value_method:, override_search:,
          object_class: @object_class, object_id: @object_id
        }.compact
      end

      def with_object(record)
        self.class.new(to_h.merge(object_class: record.class.name, object_id: record.id))
      end

      def fetch_results(search:, params:, page: 1)
        records = call_scope(search, params)
        records = apply_ct_search(records, search.to_s)
        return [nil, records.first(RESULTS_LIMIT)] unless records.is_a?(ActiveRecord::Relation)

        count = records.count
        count = count.size unless count.is_a?(Integer)
        pagy = Pagy.new(count:, page:, items: RESULTS_LIMIT, overflow: :empty_page)
        [pagy, records.offset(pagy.offset).limit(pagy.items)]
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

      def call_scope(search, params)
        arguments = dependent_values(params)
        arguments[:search] = search.to_s

        begin
          ar_model.public_send(scope_name, **arguments)
        rescue ArgumentError
          ar_model.public_send(scope_name)
        end
      end

      def apply_ct_search(records, search)
        return records if override_search || search.blank? || !records.is_a?(ActiveRecord::Relation)

        filters = search_filters
        return records if filters.blank?

        Catalyst::Models::Filter.ct_search_filter(search, records, filters)
      end

      def search_filters
        catalyst_model = Catalyst::Model.find_by(name: model)
        return [] if catalyst_model.blank?

        Array(Catalyst::Models::Action.find_by(catalyst_model, name: "index")&.filters)
          .select { |filter| filter.filter_type == :search }
      end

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
