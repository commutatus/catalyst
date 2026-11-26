module CmAdmin
  module Actions
    module GlobalSearch
      class Search < Base
        def call
          query = params[:q].to_s.strip

          results = []
          results_mutex = Mutex.new
          current_user = Current.user
          current_permissions = CmCurrent.user_permissions
          pool = Concurrent::FixedThreadPool.new(ENV.fetch("GLOBAL_SEARCH_THREAD_POOL_SIZE", 5).to_i)

          begin
            CmAdmin.config.global_search_models.each_with_index do |model, index|
              pool.post do
                Current.user = current_user
                CmCurrent.user_permissions = current_permissions

                cm_admin_model = CmAdmin::Model.find_by(name: model.name)
                next unless searchable?(cm_admin_model)

                records = scoped_records(cm_admin_model)
                action = CmAdmin::Models::Action.find_by(cm_admin_model, name: "index")
                records = CmAdmin::Models::Filter.cm_search_filter(query, records, action&.filters)
                records = records.limit(5).to_a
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
          ensure
            pool.shutdown
            pool.wait_for_termination
          end

          results.sort_by! { |result| result[:order_index] }

          respond(turbo_stream: {
            stream: {
              action: :update,
              target: "global_search_results",
              partial: "cm_admin/global_search/results",
              locals: {results:, model_suggestions: find_matching_models(query)}
            }
          })
        end

        private

        def searchable?(model)
          return false if model.blank?

          action = CmAdmin::Models::Action.find_by(model, name: "index")
          CmAdmin::Authorization.allowed?(model.name, model.ar_model.new, :index) && action&.filters&.any? { |f| f.filter_type == :search }
        rescue
          false
        end

        def scoped_records(model)
          records = CmAdmin::Authorization.policy_scope(model.name, :index)
          action = CmAdmin::Models::Action.find_by(model, name: "index")
          records = records.lazy_preload(*action.eager_load_associations) if action&.eager_load_associations.present?
          (Array(model.default_scopes) + Array(action&.scopes)).compact.uniq.each { |s| records = records.send(s) }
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

          helper_context = controller.view_context

          available_columns = model.available_fields[:index]&.group_by(&:field_identifier)&.with_indifferent_access
          available_column_identifiers = available_columns.keys.map(&:to_s)

          model.global_search_fields&.filter_map do |column|
            column = available_columns[column.to_s]&.first
            next unless display_column?(column, available_column_identifiers)

            {
              field_name: column.header,
              field_value: helper_context.show_field_value(record, column)
            }
          end
        end

        def record_path(model, record)
          "#{CmAdmin::Engine.mount_path}/#{model.name.tableize}/#{record.id}"
        end

        def display_column?(column, available_fields)
          field_identifier = column&.field_identifier.to_s
          return false if field_identifier.blank?

          column.display_if.call(Current.user) && field_identifier.in?(available_fields)
        end

        def find_matching_models(query)
          sidebar_links = searchable_sidebar_links(CmAdmin.config.sidebar)
          sidebar_links_by_url = sidebar_links.index_by { |link| link[:url] }
          model_links = CmAdmin.config.cm_admin_models.filter_map do |model|
            next unless model.visible_on_sidebar

            model_name = controller.send(:translate_name, model.formatted_name.pluralize)
            next unless model_name.downcase.include?(query.downcase)
            next unless CmAdmin::Authorization.allowed?(model.name, model.ar_model.new, :index)

            url = "#{CmAdmin::Engine.mount_path}/#{model.name.tableize}"
            sidebar_links_by_url[url] || {model_name:, url:, icon: model.icon_name}
          end
          matching_sidebar_links = sidebar_links.select { |link| link[:model_name].downcase.include?(query.downcase) }

          (matching_sidebar_links + model_links).uniq { |suggestion| suggestion[:url] }
        end

        def searchable_sidebar_links(items)
          items.to_a.flat_map do |item|
            suggestions = searchable_sidebar_links(item[:children])
            next suggestions unless item[:path].present?

            # Reset the fallback model: should_display_item? may set @policy_model via
            # validate_cm_path_policy, which translate_name/extract_icon_class use when
            # the item lacks a display_name or icon_name.
            assign_instance_variable(:@policy_model, nil)
            next suggestions unless controller.send(:should_display_item?, item)

            display_name = controller.send(:translate_name, item[:display_name])
            next suggestions if display_name.blank?

            suggestions.unshift(
              model_name: display_name,
              url: controller.send(:get_route, item[:path], item[:query]),
              icon: controller.send(:extract_icon_class, item[:icon_name])
            )
          end
        end
      end
    end
  end
end
