module CmAdmin
  class FetchOptionsController < ResourceController
    def index
      model, scope_name, dependent_fields, title, value = Rails.application.message_verifier(:cm_admin_fetch_config).verified(params[:config])
      return head :not_found if model.nil?

      title ||= "cm_display_name"
      value ||= "id"
      dependent_values = dependent_fields.to_h { |field| [field.to_sym, params[field].presence] }
      records = model.constantize.public_send(scope_name, search: params[:search].to_s, **dependent_values)
      records = if records.is_a?(ActiveRecord::Relation)
        records.limit(10)
      else
        records.first(10)
      end
      render json: records.map { |record| [record.public_send(title), record.public_send(value)] }
    end
  end
end
