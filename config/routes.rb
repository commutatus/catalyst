CmAdmin::Engine.routes.draw do
  controller 'static' do
    get '/', action: 'dashboard'
    get '/access-denied', action: 'error_403'
  end

  controller 'exports' do
    post '/send_export_email', action: 'send_export_email'
  end

  # Custom routes for specific controllers
  scope 'requests' do
    get 'options', to: 'requests#options', as: 'requests_options'
  end

  scope 'widgets' do
    get 'table/:model(/:id)', to: 'widget#table', as: 'cm_widget_table'
  end

  CmAdmin.config.cm_admin_models.each do |model|
    if model.importer
      scope model.name.tableize do
        send(:get, 'import', to: "#{model.name.underscore}#import_form", as: "cm_import_form_#{model.name.underscore}")
        send(:post, 'import', to: "#{model.name.underscore}#import", as: "cm_import_#{model.name.underscore}")
      end
    end

    if model.sort_columns.present?
      scope model.name.tableize do
        send(:post, 'reset_sort_columns', to: "#{model.name.underscore}#reset_sort_columns", as: "cm_reset_sort_columns_#{model.name.underscore}")
      end
    end

    scope model.name.tableize do
      send(:post, 'cm_index_preference', to: "#{model.name.underscore}#cm_index_preference", as: "cm_index_preference_#{model.name.underscore}")
      send(:get, 'fetch_drawer', to: "#{model.name.underscore}#fetch_drawer", as: "cm_fetch_drawer_#{model.name.underscore}")
    end

    model.available_actions.sort_by(&:name).each do |act|
      scope model.name.tableize do
        # Define route only when action trail related field is present
        if act.name == 'history'
          send(:get, ':id/history', to: "#{model.name.underscore}#history", as: "cm_history_#{model.name.underscore}")
        else
          send(act.verb, act.path.present? ? act.path : act.name, to: "#{model.name.underscore}##{act.name}",
                                                                  as: "cm_#{act.name}_#{model.name.underscore}")
        end
      end
    end
  end
end
