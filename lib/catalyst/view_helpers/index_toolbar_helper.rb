module Catalyst
  module ViewHelpers
    module IndexToolbarHelper
      def index_toolbar_filters
        @filters || @current_action&.filters || []
      end

      def index_view_state_key
        [@model&.name, @action&.name].compact.join(":")
      end

      def index_toolbar_export_info
        if @associated_model.present?
          {can_export: Catalyst::Authorization.allowed?(@model.name, @ar_object, "export_#{@action.name}"), modal_id: "exportModalAssociated"}
        else
          {can_export: Catalyst::Authorization.allowed?(@model.name, @model.ar_model, :export), modal_id: "exportModalIndex"}
        end
      end

      def can_display_new_associated_action?
        return false unless @associated_model.present?
        return false unless @associated_model.available_actions&.map(&:name)&.include?("new")
        return false unless Catalyst::Authorization.allowed?(@model.name, @ar_object, "new_#{@action.name}")
        return false unless @current_action&.allow_create_action&.call

        true
      end

      def new_associated_record_url
        association = @ar_object.class.reflect_on_all_associations.find do |assoc|
          if assoc.polymorphic?
            assoc.foreign_type == "#{@associated_model.singular_route_key}_type"
          else
            assoc.table_name == @associated_model.ar_model.table_name && assoc.name.to_s == @action&.child_records.to_s
          end
        end

        polymorphic_name = polymorphic_association?(association) ? association.inverse_of.name : ""
        foreign_key = association&.foreign_key

        association_query = {
          associated_id: @ar_object.id,
          associated_class: @ar_object.class.name.underscore,
          polymorphic_name: polymorphic_name,
          foreign_key: foreign_key,
          referrer: request.path
        }.compact_blank

        association_query[:view_type] = params[:view_type] if params[:view_type].present?
        association_query[:ct_bc] = normalize_ct_bc(params[:ct_bc]) if params[:ct_bc].present?

        "#{Catalyst::Engine.mount_path}/#{@associated_model.route_key}/new?#{association_query.to_query}"
      end

      def index_toolbar_view_type
        view_type = @current_action.view_type.to_s
        return "card" if view_type.in?(%w[card_view card])
        return "kanban" if view_type.in?(%w[kanban_view kanban]) && @current_action.kanban_attr.key?(:column_name).present?

        nil
      end

      def index_toolbar_view_types
        [index_toolbar_view_type, ("calendar" if @current_action.calendar?)].compact
      end

      def index_toolbar_sort_entity
        @associated_model || @model
      end

      def index_toolbar_sort_ar_object
        @associated_model.present? ? @associated_ar_object : @ar_object
      end

      def view_type_to_icon_class
        {table: "fa fa-table", card: "fa fa-grid", kanban: "fa-regular fa-chart-kanban", calendar: "fa-regular fa-calendar"}.with_indifferent_access
      end

      def ct_page_view_state_fields
        defaults = Catalyst::PageView::VIEW_STATE_DEFAULTS.merge(
          filter_params: @model.default_filters(filter_list: index_toolbar_filters),
          sort_params: Catalyst::Models::Sort.default_sort_params(sort_entity: index_toolbar_sort_entity).transform_values(&:compact),
          visible_columns: default_visible_columns,
          hidden_columns: default_hidden_columns
        )
        defaults.to_h do |attribute, default|
          value = default.is_a?(Enumerable) ? default.to_json : default.to_s
          [attribute, {value: value, data: {ct_page_view_target: attribute.to_s.camelize(:lower), default: value}}]
        end
      end

      private

      def default_visible_columns
        Array(@available_fields).select { |field| field.display_if.call(::Current.user) && field.viewable }.map(&:field_name)
      end

      def default_hidden_columns
        Array(@available_fields).select { |field| field.display_if.call(::Current.user) && !field.viewable }.map(&:field_name)
      end

      def polymorphic_association?(association)
        association&.inverse_of&.options&.dig(:polymorphic)
      end
    end
  end
end
