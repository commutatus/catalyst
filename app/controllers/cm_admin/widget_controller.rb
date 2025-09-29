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

      table = find_table_by_id(@current_action, params[:id])

      respond_to do |format|
        format.html { render partial: "cm_admin/main/show_table", locals: { table: table } }
        format.turbo_stream { 
          render turbo_stream: turbo_stream.update( 
            params[:frame_id] || "widget_table_#{params[:model]}_#{params[:id]}", 
            partial: "cm_admin/main/show_table", 
            locals: { table: table }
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

      @current_action.widgets.each do |widget|
        return widget.table if widget.table_id == table_id
      end
      
      CmAdmin::Models::Table.new(model.name.underscore.pluralize, associated_model_name: model.name) unless table_id.present?
    end
  end
end