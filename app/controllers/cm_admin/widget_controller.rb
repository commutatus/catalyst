module CmAdmin
  class WidgetController < ApplicationController
    include Pundit::Authorization
    include Pagy::Backend
    include CmAdmin::ApplicationHelper
    helper CmAdmin::ViewHelpers

    before_action :set_current_user_permission

    # in app/controllers/cm_admin/widget_controller.rb
    def table
      associated_model_name = params[:model]&.classify

      @model = CmAdmin::Model.find_by(name: associated_model_name)

      @current_action = CmAdmin::Models::Action.find_by(@model, name: params[:parent_action])
      
      unless @current_action
        available_actions = @model.available_actions.map(&:name).join(', ')
        raise "Action '#{params[:parent_action]}' not found for model '#{@model.name}'. Available actions: #{available_actions}"
      end

      table_widget = find_table_by_id(@current_action, params[:id])
      
      unless table_widget
        raise "Table widget with ID '#{params[:id]}' not found in action '#{params[:parent_action]}' for model '#{@model.name}'"
      end

      # Get the base records for the table's associated model
      table_model = table_widget.associated_model_name.constantize
      table_records = table_model.all
      
      # Apply eager loading if specified
      table_records = table_records.includes(table_widget.eager_load) if table_widget.eager_load.present?
      
      # Apply filters and sorting from parent action (dashboard/index)
      result = OpenStruct.new
      if @model.filters.present? || @model.sort_columns.present?
        # Use the parent model's filters and sorting
        context_object = @model.ar_model.new
        sort_column = @model.effective_sort_column(context_object, params[:sort_column])
        sort_direction = params[:sort_direction] || @model.default_sort_direction
        sort_datatype = params[:sort_datatype] || @model.default_sort_datatype
        
        # Apply sorting
        if sort_column.present?
          table_records = sort_records(@model, table_records, sort_column, sort_direction, sort_datatype)
        end
        
        # Apply filters
        table_records = CmAdmin::Models::Filter.filtered_data(@model.filter_params(params), table_records, @model.filters)
        
        # Paginate
        pagy, paginated_records = pagy(table_records, items: table_widget.per_page)
        result.data = paginated_records
        result.pagy = pagy
      else
        # No filters or sorting, just paginate
        pagy, paginated_records = pagy(table_records, items: table_widget.per_page)
        result.data = paginated_records
        result.pagy = pagy
      end

      respond_to do |format|
        format.html { render partial: "cm_admin/main/show_table", locals: { table: table_widget, result: result } }
        format.turbo_stream { 
          render turbo_stream: turbo_stream.update( 
            params[:frame_id] || "widget_table_#{params[:model]}_#{params[:id]}", 
            partial: "cm_admin/main/show_table", 
            locals: { table: table_widget, result: result }
          ) 
        }
      end
    end

    private

    def set_current_user_permission
      CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user.cm_role.present?
    end

    def sort_records(cm_model, records, sort_column, sort_direction, sort_datatype)
      sort_config = cm_model.sort_columns.find { |c| c[:column] == sort_column }
      if sort_config&.dig(:sort_with).present?
        sort_scope = sort_config[:sort_with]
        return records.send(sort_scope, sort_direction)
      end

      jsonb_column = find_jsonb_column(cm_model, sort_column)
      if jsonb_column.present?
        return records.order(Arel.sql("CAST(#{cm_model.ar_model.table_name}.#{jsonb_column}->>'#{sort_column}' AS #{sort_datatype}) #{sort_direction} NULLS LAST"))
      end

      reflection = find_sortable_association(cm_model, sort_column)
      if reflection.present?
        assoc_column = sort_column.to_s.sub("#{reflection.name}_", '')
        records = records.joins(reflection.name)
        assoc_cm_model = CmAdmin::Model.find_by(name: reflection.class_name)
        jsonb_column = find_jsonb_column(assoc_cm_model, assoc_column)
        if jsonb_column.present?
          return records.order(Arel.sql("CAST(#{reflection.table_name}.#{jsonb_column}->>'#{assoc_column}' AS #{sort_datatype}) #{sort_direction} NULLS LAST"))
        end

        if reflection.macro == :has_many
          records = records.select("DISTINCT(#{cm_model.ar_model.table_name}.*), #{reflection.table_name}.#{assoc_column}")
        end

        return records.order("#{reflection.table_name}.#{assoc_column} #{sort_direction} NULLS LAST")
      end

      records.order("#{cm_model.ar_model.table_name}.#{sort_column} #{sort_direction} NULLS LAST")
    end

    def find_jsonb_column(cm_model, sort_column)
      return unless cm_model.ar_model.column_for_attribute(sort_column).present?

      cm_model.ar_model.columns.find do |col|
        col.type == :jsonb && cm_model.ar_model.store_accessor(col.name.to_sym)&.include?(sort_column.to_sym)
      end&.name
    end

    def find_sortable_association(cm_model, sort_column)
      cm_model.ar_model.reflect_on_all_associations.find do |assoc|
        assoc.macro.in?(%i[belongs_to has_one has_many]) && sort_column.start_with?("#{assoc.name}_")
      end
    end


    def find_table_by_id(action, table_id)
      # Search through available_fields for the action to find widgets in sections
      fields = @model.available_fields[action.name.to_sym] || []
      
      fields.each do |entity|
        # Check if entity is a Section with widgets
        if entity.is_a?(CmAdmin::Models::Section) && entity.widgets.present?
          entity.widgets.each do |widget|
            if widget.is_a?(CmAdmin::Models::Table) && widget.table_id == table_id
              return widget
            end
          end
        end
        
        # Check if entity is a Row
        if entity.is_a?(CmAdmin::Models::Row)
          # Check Row's direct widgets
          if entity.widgets.present?
            entity.widgets.each do |widget|
              if widget.is_a?(CmAdmin::Models::Table) && widget.table_id == table_id
                return widget
              end
            end
          end
          
          # Check Row's sections
          if entity.sections.present?
            entity.sections.each do |section|
              if section.widgets.present?
                section.widgets.each do |widget|
                  if widget.is_a?(CmAdmin::Models::Table) && widget.table_id == table_id
                    return widget
                  end
                end
              end
            end
          end
        end
      end
      
      # Fallback: return nil explicitly if not found
      nil
    end
  end
end