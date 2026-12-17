module Catalyst
  module Actions
    class RowActions < Base
      def call
        return head(:not_found) if model.blank?

        assign_instance_variable(:@ar_object, find_permitted_record)
        locals = {ct_model: model, ar_object:, is_kanban_view: params[:is_kanban_view] == "true",
                  referrer: params[:referrer], ct_bc: ct_bc_from_url(params[:referrer])}
        respond(turbo_stream: {stream: {action: :update, target: "row-actions-#{ar_object.id}", partial: "catalyst/main/row_action_items", locals:}})
      rescue ActiveRecord::RecordNotFound
        head(:not_found)
      end

      private

      def find_permitted_record
        permitted = record_action_names.select { |name| Catalyst::Authorization.allowed?(model.name, model.ar_model, name) }
        raise ::Pundit::NotAuthorizedError if permitted.empty?

        permitted.each do |name|
          return fetch_ar_object(scoped_records_source(action_name: name), params[:id], action_name: name)
        rescue ActiveRecord::RecordNotFound
          next
        end
        raise ActiveRecord::RecordNotFound
      end

      def record_action_names
        member_actions = model.available_actions.select { |action| action.action_type == :custom && action.route_type.to_s == "member" }
        %w[index show edit destroy] + member_actions.map(&:name)
      end
    end
  end
end
