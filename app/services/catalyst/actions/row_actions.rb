module Catalyst
  module Actions
    class RowActions < Base
      def call
        return head(:not_found) if model.blank?

        assign_instance_variable(:@ar_object, fetch_ar_object(scoped_records_source(action_name: "index"), params[:id]))
        locals = {ct_model: model, ar_object:, is_kanban_view: params[:is_kanban_view] == "true",
                  referrer: params[:referrer], ct_bc: ct_bc_from_url(params[:referrer])}
        respond(turbo_stream: {stream: {action: :update, target: "row-actions-#{ar_object.id}", partial: "catalyst/main/row_action_items", locals:}})
      rescue ActiveRecord::RecordNotFound
        head(:not_found)
      end
    end
  end
end
