module Catalyst
  module Actions
    module Helpers
      module Drawer
        def set_parent_association_from_drawer
          field_id = (params[:from_field_id].presence || params.dig(:ct_drawer, :from_field_id)).to_s
          return if field_id.blank?

          parent_id, parent_model_from_referer = extract_parent_id_from_referer
          return unless parent_id.present?

          begin
            reflections = ar_object.class.reflect_on_all_associations(:belongs_to)

            reflection = reflections.find { |r| field_id.include?(r.foreign_key.to_s) } ||
              reflections.find { |r| field_id.include?(r.name.to_s) }

            return unless reflection

            if reflection.polymorphic?
              return unless parent_model_from_referer

              parent_record = find_drawer_parent(parent_model_from_referer, parent_id)
              return unless parent_record

              foreign_type = reflection.foreign_type || "#{reflection.name}_type"
              foreign_key = reflection.foreign_key

              if ar_object.respond_to?(:"#{foreign_type}=") && ar_object.respond_to?(:"#{foreign_key}=")
                ar_object.public_send(:"#{foreign_type}=", parent_record.class.name)
                ar_object.public_send(:"#{foreign_key}=", parent_record.id)
              end
            else
              parent_model = reflection.klass
              parent_record = find_drawer_parent(parent_model, parent_id)
              return unless parent_record

              if ar_object.respond_to?(:"#{reflection.name}=")
                ar_object.public_send(:"#{reflection.name}=", parent_record)
              elsif ar_object.respond_to?(:"#{reflection.foreign_key}=")
                ar_object.public_send(:"#{reflection.foreign_key}=", parent_record.id)
              end
            end
          rescue NameError, ActiveRecord::RecordNotFound => e
            Rails.logger.error("Failed to set parent association from drawer: #{field_id} - #{e.message}")
          end
        end

        def find_drawer_parent(parent_model, parent_id)
          Catalyst::Authorization.records_for(parent_model.name, :show).find_by(id: parent_id)
        end

        def extract_parent_id_from_referer
          referer = request.referer
          return [nil, nil] if referer.blank?

          path = begin
            URI.parse(referer).path
          rescue URI::InvalidURIError
            nil
          end
          return [nil, nil] if path.blank?

          route_params = begin
            Rails.application.routes.recognize_path(path)
          rescue ActionController::RoutingError
            nil
          end
          return [nil, nil] unless route_params

          parent_id = route_params[:id]
          parent_model = if route_params[:controller].present?
            referred_controller_name = route_params[:controller].split("/").last
            Catalyst::Model.find_by_singular_route_key(referred_controller_name)&.ar_model ||
              referred_controller_name.classify.safe_constantize
          end

          [parent_id, parent_model]
        end
      end
    end
  end
end
