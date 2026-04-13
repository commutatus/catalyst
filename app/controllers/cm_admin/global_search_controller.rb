module CmAdmin
  class GlobalSearchController < ApplicationController
    include Pundit::Authorization
    include CmAdmin::ViewHelpers
    helper CmAdmin::ViewHelpers
    helper ::LocalTimeHelper

    before_action :set_current_user_permission

    def search
      query = params[:q].to_s.strip

      results = []
      results_mutex = Mutex.new
      threads = []
      current_user = Current.user
      current_permissions = CmCurrent.user_permissions

      CmAdmin.config.global_search_models.each_with_index do |model, index|
        threads << Thread.new do
          Current.user = current_user
          CmCurrent.user_permissions = current_permissions

          ActiveRecord::Base.connection_pool.with_connection do
            cm_admin_model = CmAdmin::Model.find_by(name: model.name)
            next unless searchable?(cm_admin_model)

            records = scoped_records(cm_admin_model)
            filters = CmAdmin::Models::Action.find_by(cm_admin_model, name: 'index').filters
            records = CmAdmin::Models::Filter.cm_search_filter(query, records, filters)
            records = records.limit(5)
            next if records.empty?

            result = {
              model_name: cm_admin_model.formatted_name.pluralize,
              records: records.map do |record|
                {
                  title: format_record_title(record, cm_admin_model),
                  subtitle_fields: format_subtitle_fields(record, cm_admin_model),
                  url: record_path(cm_admin_model, record),
                  icon: cm_admin_model.icon_name
                }
              end,
              order_index: index
            }

            results_mutex.synchronize { results << result }
          end
        end
      end

      threads.each(&:join)
      results.sort_by! { |result| result[:order_index] }

      render turbo_stream: turbo_stream.update(
        'global_search_results',
        partial: 'cm_admin/global_search/results',
        locals: { results: results }
      )
    end

    private

    def searchable?(model)
      return false if model.blank?

      policy = "CmAdmin::#{model.name}Policy".safe_constantize
      return false unless policy

      action = CmAdmin::Models::Action.find_by(model, name: 'index')
      policy.new(Current.user, model.ar_model).index? && action&.filters&.any? { |f| f.filter_type == :search }
    rescue StandardError
      false
    end

    def scoped_records(model)
      scope_class = "CmAdmin::#{model.name}PolicyIndexScope".constantize
      records = scope_class.new(Current.user, model.name.constantize).resolve
      action = CmAdmin::Models::Action.find_by(model, name: 'index')
      (Array(model.default_scopes) + Array(action.scopes)).compact.uniq.each { |s| records = records.send(s) }
      records
    end

    def format_record_title(record, model)
      if record.respond_to?(:cm_display_name) && record.cm_display_name.present?
        record.cm_display_name
      else
        "#{model.formatted_name} ##{record.id}"
      end
    end

    def format_subtitle_fields(record, model)
      return [] if model.blank?

      helper_context = view_context

      model.available_fields[:index]&.filter_map do |column|
        next unless display_column?(model, column)

        {
          field_name: column.header,
          field_value: helper_context.show_field_value(record, column)
        }
      end
    end

    def record_path(model, record)
      "#{CmAdmin::Engine.mount_path}/#{model.name.tableize}/#{record.id}"
    end

    def set_current_user_permission
      cm_role = Current.user.cm_role
      return unless cm_role.present?

      cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: 1.day) do
        cm_role.cm_permissions
      end
      CmCurrent.user_permissions = cm_permissions || []
    end

    def display_column?(model, column)
      field_identifier = column.field_identifier.to_s
      return false if field_identifier.blank?

      column.display_if.call(Current.user) && field_identifier.in?(model.global_search_fields.map(&:to_s))
    end
  end
end
