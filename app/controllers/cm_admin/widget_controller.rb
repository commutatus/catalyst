module CmAdmin
  class WidgetController < ApplicationController
    include Pundit::Authorization
    include Pagy::Backend

    before_action :set_current_user_permission

    # in app/controllers/cm_admin/widget_controller.rb
    def table
      associated_model_name = params[:model]&.classify

      @model = CmAdmin::Model.find_by(name: associated_model_name)

      @index_action = CmAdmin::Models::Action.find_by(@model, name: 'index')

      records = apply_scopes(@model.ar_model.all)

      @current_action = CmAdmin::Models::Action.find_by(@model, name: params[:parent_action])
      byebug
      
      unless @current_action
        available_actions = @model.available_actions.map(&:name).join(', ')
        raise "Action '#{params[:parent_action]}' not found for model '#{@model.name}'. Available actions: #{available_actions}"
      end

      table = find_table_by_id(@current_action, params[:id])
      
      unless table
        raise "Table widget with ID '#{params[:id]}' not found in action '#{params[:parent_action]}' for model '#{@model.name}'"
      end

      # Get the base records for the table's associated model
      table_model = table.associated_model_name.constantize
      table_records = table_model.all
      
      # Apply scopes if specified
      if table.scopes.present?
        table.scopes.each do |scope|
          table_records = table_records.send(scope)
        end
      end
      
      # Apply eager loading if specified
      table_records = table_records.includes(table.eager_load) if table.eager_load.present?

      respond_to do |format|
        format.html { render partial: "cm_admin/main/show_table", locals: { table: table, records: table_records } }
        format.turbo_stream { 
          render turbo_stream: turbo_stream.update( 
            params[:frame_id] || "widget_table_#{params[:model]}_#{params[:id]}", 
            partial: "cm_admin/main/show_table", 
            locals: { table: table, records: table_records }
          ) 
        }
      end
    end

    private

    def set_current_user_permission
      CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user.cm_role.present?
    end

    def apply_scopes(records)
      @index_action.scopes.each do |scope|
        records = records.send(scope)
      end
      records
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