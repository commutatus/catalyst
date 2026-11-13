module CmAdmin
  class FetchOptionsController < ResourceController
    RESULTS_LIMIT = 10

    def index
      config = verified_fetch_config
      return head :not_found unless config

      records = fetch_records(config)
      render json: records.map { |record| [record.public_send(config[:title]), record.public_send(config[:value])] }
    end

    private

    def verified_fetch_config
      payload = Rails.application.message_verifier(:cm_admin_fetch_config).verified(params[:config])
      payload.symbolize_keys if payload.is_a?(Hash)
    end

    def fetch_records(config)
      records = config[:model].constantize.public_send(config[:scope_name],
        search: params[:search].to_s, **dependent_values(config))
      records.is_a?(ActiveRecord::Relation) ? records.limit(RESULTS_LIMIT) : records.first(RESULTS_LIMIT)
    end

    def dependent_values(config)
      values = config[:dependent_fields].to_h { |field| [field.to_sym, params[field].presence] }
      values[:object_class] = config[:object_class] if config[:object_class].present?
      values[:object_id] = config[:object_id] if config[:object_id].present?
      values
    end
  end
end
