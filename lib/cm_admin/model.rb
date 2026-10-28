require_relative "constants"
require_relative "models/action"
require_relative "models/importer"
require_relative "models/custom_action"
require_relative "models/bulk_action"
require_relative "models/nested_field"
require_relative "models/field"
require_relative "models/form_field"
require_relative "models/blocks"
require_relative "models/column"
require_relative "models/filter"
require_relative "models/sort"
require_relative "models/export"
require_relative "models/section"
require_relative "models/row"
require_relative "models/tab"
require_relative "models/dsl_method"
require_relative "models/alert"
require_relative "models/chart"
require_relative "models/metric_card"
require_relative "models/table"

require "pagy"
require "axlsx"
require "pundit"
require "local_time"
require "csv_importer"
require "dry-validation"
require "blueprinter"

module CmAdmin
  class Model
    include Pagy::Backend
    include Models::Blocks
    include Models::DslMethod
    include CmAdmin::Engine.routes.url_helpers

    MCP_ALL_ACTIONS = %i[list get aggregate].freeze
    CONFIG_OPTION_NOT_SET = Object.new.freeze

    # Never allow a permission scope to reach these ActiveRecord methods, even
    # if a host app accidentally adds one to `policy_scopes`.
    FORBIDDEN_PERMISSION_SCOPES = %w[
      delete_all destroy_all update_all insert_all upsert_all
      delete_by destroy_by touch_all update_columns update_column
      update_counters increment_counter decrement_counter
      find_by_sql select_all exec_query exec_update
      unscoped
    ].freeze

    attr_accessor :available_actions, :actions_set, :available_fields, :current_action, :params, :filters,
      :available_tabs, :bulk_actions, :alerts, :sort_columns, :tables
    attr_writer :additional_permitted_fields, :icon_name, :display_name, :override_policy, :visible_on_sidebar,
      :global_search_fields, :mcp_enabled, :description

    attr_reader :name, :ar_model, :importer

    def initialize(entity, &)
      @name = entity.name
      @display_name = entity.name.titleize
      @ar_model = entity
      @visible_on_sidebar = true
      @icon_name = "fa fa-th-large"
      @available_actions ||= []
      @bulk_actions ||= []
      @additional_permitted_fields ||= []
      @current_action = nil
      @available_tabs ||= []
      @available_fields ||= {index: [], show: [], edit: [], new: [], import: []}.with_indifferent_access
      @params = nil
      @override_policy = false
      @filters ||= []
      @policy_scopes ||= [{display_name: "Full Access", scope_name: "all"}]
      @default_scopes ||= []
      @sort_columns ||= []
      @comments_tab ||= {}
      @global_search_fields ||= %i[id created_at updated_at]
      @mcp_enabled = false
      default_sort_columns
      instance_eval(&) if block_given?
      actions unless @actions_set
      define_controller
      define_pundit_policy(@ar_model) unless @override_policy
    end

    class << self
      def find_by(search_hash)
        CmAdmin.config.cm_admin_models_by_name[search_hash[:name]]
      end

      def delete_entity(entity_name)
        CmAdmin.config.remove_cm_admin_model(entity_name)
      end
    end

    def icon_name(value = CONFIG_OPTION_NOT_SET)
      return @icon_name if value.equal?(CONFIG_OPTION_NOT_SET)

      self.icon_name = value
    end

    def display_name(value = CONFIG_OPTION_NOT_SET)
      return @display_name if value.equal?(CONFIG_OPTION_NOT_SET)

      self.display_name = value
    end

    def visible_on_sidebar(value = CONFIG_OPTION_NOT_SET)
      return @visible_on_sidebar if value.equal?(CONFIG_OPTION_NOT_SET)

      self.visible_on_sidebar = value
    end

    def comments_tab(value = CONFIG_OPTION_NOT_SET)
      return @comments_tab if value.equal?(CONFIG_OPTION_NOT_SET)

      action = CmAdmin::Models::Action.new(name: "comments", verb: "get", path: ":id/comments", partial: "cm_admin/main/comments",
        layout_type: "cm_association_index", action_type: :tab, display_type: :page,
        model_name: name, associated_model_name: "CmComment")
      @available_actions << action
      @available_tabs << CmAdmin::Models::Tab.new(value[:tab_name].presence || "Comments", "comments", nil, true)
      @comments_tab = value.with_indifferent_access
    end

    def policy_scopes(value = CONFIG_OPTION_NOT_SET)
      return @policy_scopes if value.equal?(CONFIG_OPTION_NOT_SET)

      @policy_scopes = ([{display_name: "Full Access", scope_name: "all"}] + value).uniq
    end

    # The only scopes that may be stored in a permission row for this model.
    #
    # This is the write-time and read-time allowlist. It is derived from the
    # declared `policy_scopes` (plus the associated model's scopes for tab
    # actions) and always excludes destructive ActiveRecord bulk methods.
    def allowed_permission_scopes(action_name = nil)
      scopes = Array(policy_scopes).filter_map { |entry| permission_scope_name(entry) }

      action = permission_scope_action(action_name)
      if action&.tab_action?
        associated_model = associated_model_for(action)
        scopes.concat(associated_model.allowed_permission_scopes) if associated_model.present?
      end

      scopes
        .map { |scope| CmAdmin::PermissionScopes.normalize(scope) }
        .reject(&:blank?)
        .reject { |scope| FORBIDDEN_PERMISSION_SCOPES.include?(scope) }
        .uniq
        .freeze
    end

    def permission_scope_allowed?(scope_name, action_name = nil)
      CmAdmin::PermissionScopes.allowed?(scope_name, model: self, action_name:)
    end

    # Resolve the model config behind a tab action. `associated_model_name` is
    # usually enough, but some tabs are declared with an association name (for
    # example `user_pat_tokens`), so fall back to the association's class.
    def associated_model_for(action)
      return if action.blank?

      associated_model = CmAdmin::Model.find_by(name: action.associated_model_name)
      return associated_model if associated_model.present?
      return if action.child_records.blank?

      reflection = ar_model.reflect_on_association(action.child_records.to_sym)
      return if reflection.nil?

      CmAdmin::Model.find_by(name: reflection.klass.name)
    rescue NameError, ArgumentError
      # Some tabs use an association whose class is not an admin model (or is
      # not loaded yet). Such tabs have no permission scopes to offer.
      nil
    end

    def default_scopes(value = CONFIG_OPTION_NOT_SET)
      return @default_scopes if value.equal?(CONFIG_OPTION_NOT_SET)

      @default_scopes = Array(value)
    end

    def additional_permitted_fields(value = CONFIG_OPTION_NOT_SET)
      return @additional_permitted_fields if value.equal?(CONFIG_OPTION_NOT_SET)

      self.additional_permitted_fields = value
    end

    def override_policy(value = CONFIG_OPTION_NOT_SET)
      return @override_policy if value.equal?(CONFIG_OPTION_NOT_SET)

      self.override_policy = value
    end

    def global_search_fields(value = CONFIG_OPTION_NOT_SET)
      return @global_search_fields if value.equal?(CONFIG_OPTION_NOT_SET)

      self.global_search_fields = value
    end

    def mcp_enabled(value = CONFIG_OPTION_NOT_SET)
      return @mcp_enabled if value.equal?(CONFIG_OPTION_NOT_SET)

      self.mcp_enabled = value
    end

    def description(value = CONFIG_OPTION_NOT_SET)
      return @description if value.equal?(CONFIG_OPTION_NOT_SET)

      self.description = value
    end

    def actions(only: [], except: [])
      acts = CmAdmin::DEFAULT_ACTIONS.keys
      acts &= ([] << only).flatten if only.present?
      acts -= ([] << except).flatten if except.present?

      acts.each do |act|
        action_defaults = CmAdmin::DEFAULT_ACTIONS[act]
        action = CmAdmin::Models::Action.new(name: act.to_s, verb: action_defaults[:verb], path: action_defaults[:path])
        if action.name == "destroy"
          action.display_name = "Delete"
          action.icon_name = "fa fa-trash"
          action.confirmation_text = "Delete"
          action.page_title = "Delete #{@ar_model.name.singularize.titleize}"
          action.page_description = "Are you sure you want to delete this #{@ar_model.name.singularize.titleize}?"
        end
        @available_actions << action
      end
      @actions_set = true
    end

    def mcp_actions(only: [], except: [])
      @mcp_enabled = true
      acts = MCP_ALL_ACTIONS.dup
      acts &= Array(only).map(&:to_sym) if only.present?
      acts -= Array(except).map(&:to_sym) if except.present?
      @available_mcp_actions = acts
    end

    def available_mcp_actions
      @available_mcp_actions ||= MCP_ALL_ACTIONS
    end

    def importable(class_name:, importer_type:, sample_file_path: nil, route_type: :collection, display_if: nil, page_configuration: {},
      page_title: nil, page_description: nil, display_name: nil, &)
      @importer = CmAdmin::Models::Importer.new(class_name:, importer_type:, sample_file_path:, route_type:, display_if:, page_configuration:)
      page_title ||= page_configuration[:title] || "Import #{formatted_name}"
      page_description ||= page_configuration[:description] || "Import files by uploading a CSV or Excel file."
      @submit_button_text ||= page_configuration[:submit_button_text] || "Import"
      previous_action = @current_action
      @current_action = CmAdmin::Models::Action.find_by(self, name: "import")
      unless @current_action
        path = (route_type == :collection) ? "import" : ":id/import"
        @current_action = CmAdmin::Models::Action.new(
          name: "import",
          verb: :get,
          path:,
          action_type: :default,
          model_name: name,
          route_type: route_type
        )
        @available_actions << @current_action
      end
      @current_action.set_values(display_name, page_title, page_description, nil, nil)
      @current_action.display_if = display_if || ->(_) { true }
      if block_given?
        instance_eval(&)
        @import_form_provided = true
      end
      unless @import_form_provided
        cm_section "Import Data" do
          form_field :import_file, input_type: :single_file_upload, label: false, is_required: true
          form_field :associated_model_id, input_type: :hidden if route_type == :member
          alert_box partial: "cm_admin/main/default_import_notes"
        end
      end
      @current_action = previous_action
    end

    def custom_controller_action(action_name, params)
      current_action = CmAdmin::Models::Action.find_by(self, name: action_name.to_s)
      return unless current_action

      @current_action = current_action
      @ar_object = @ar_model.name.classify.constantize.find(params[:id])
      if @current_action.child_records
        child_records = @ar_object.send(@current_action.child_records)
        @associated_model = CmAdmin::Model.find_by(name: @ar_model.reflect_on_association(@current_action.child_records).klass.name)
        @associated_ar_object = if child_records.is_a? ActiveRecord::Relation
          filter_by(params, child_records)
        else
          child_records
        end
        return @ar_object, @associated_model, @associated_ar_object
      end
      @ar_object
    end

    def mcp_enabled?
      CmAdmin.config.mcp_enabled && @mcp_enabled
    end

    def default_sort_columns
      %i[created_at updated_at].each do |column|
        next if @sort_columns.find { |col| col.column == column }
        next unless @ar_model.column_names.include?(column.to_s)

        @sort_columns << CmAdmin::Models::Sort.new(column:)
      end
    end

    def formatted_name
      @display_name.presence || @name.titleize
    end

    def model_name
      @display_name.present? ? @display_name : @name
    end

    def filter_params(params, action: nil)
      params = params.with_indifferent_access if params.is_a?(Hash)
      filter_list = (action&.filters || []).compact
      raw_filters = CmAdmin::Utils.decode_filter_params(params[:filters])
      permitted_params = extract_permitted_filter_params(raw_filters, filter_list)
      return permitted_params if params[:clear_filters].present?

      apply_default_filters(permitted_params, action:)
    end

    def default_filters(action: nil, filter_list: action&.filters)
      filter_list = Array(filter_list).compact
      default_filter_params = {}
      filter_list.each do |filter|
        next unless filter.default_value.present?

        value = filter.default_value.call
        case filter.filter_type
        when :search
          default_filter_params["search"] = value
        when :date, :range
          default_filter_params["date"] ||= {}
          default_filter_params["date"][filter.db_column_name.to_s] = value
        when :single_select
          default_filter_params["single_select"] ||= {}
          default_filter_params["single_select"][filter.db_column_name.to_s] = value
        when :multi_select
          default_filter_params["multi_select"] ||= {}
          default_filter_params["multi_select"][filter.db_column_name.to_s] = value
        end
      end
      default_filter_params.with_indifferent_access
    end

    private

    def extract_permitted_filter_params(permitted_params, filter_list)
      return {} if permitted_params.blank?

      date_columns = extract_filter_columns(filter_list, :date)
      range_columns = extract_filter_columns(filter_list, :range)
      single_select_columns = extract_filter_columns(filter_list, :single_select)
      multi_select_columns = extract_multi_select_columns(filter_list)

      filter_parameters = if permitted_params.is_a?(ActionController::Parameters)
        permitted_params
      else
        ActionController::Parameters.new(permitted_params)
      end
      permitted_params = filter_parameters.permit(:search,
        date: date_columns,
        range: range_columns,
        single_select: single_select_columns,
        multi_select: multi_select_columns)
      advanced = filter_parameters[:advanced]
      if advanced.present? && advanced.is_a?(Array)
        processed_advanced = advanced.filter_map do |item|
          item = item.to_unsafe_h if item.respond_to?(:to_unsafe_h)
          item.presence
        end

        permitted_params[:advanced] = processed_advanced
      end
      permitted_params = permitted_params.slice(:search, :advanced) if permitted_params[:advanced].present?
      permitted_params.permit!.to_h.with_indifferent_access
    end

    def extract_filter_columns(filter_list, filter_type)
      filter_list.select { |x| x.filter_type.eql?(filter_type) }.map(&:db_column_name)
    end

    def extract_multi_select_columns(filter_list)
      filter_list.select { |x| x.filter_type.eql?(:multi_select) }.map { |x| {x.db_column_name.to_s => []} }
    end

    def apply_default_filters(permitted_params, action: nil)
      defaults = default_filters(action:)
      return defaults if permitted_params.blank?

      defaults = defaults.slice("search") if permitted_params["advanced"].present?
      result = permitted_params.dup
      defaults.each do |filter_type, values|
        if filter_type == "search"
          result["search"] ||= values
        else
          result[filter_type] ||= {}
          values.each do |column_name, default_value|
            result[filter_type][column_name] ||= default_value
          end
        end
      end
      result
    end

    # Controller defined for each model
    # If model is User, controller will be UsersController
    def define_controller
      available_actions = @available_actions
      if available_actions.present?
        klass = Class.new(CmAdmin::ResourceController) do
          include Pundit::Authorization

          rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

          available_actions.each do |action|
            define_method action.name.to_sym do
              # controller_name & action_name from ActionController
              @model = CmAdmin::Model.find_by(name: controller_name.classify)
              @model.params = params
              @action = CmAdmin::Models::Action.find_by(@model, name: action_name)
              @model.current_action = @action
              send(@action.controller_action_name, params)
              # @ar_object = @model.try(@action.parent || action_name, params)
            end
          end

          def pundit_user
            Current.user
          end

          private

          def user_not_authorized
            flash[:alert] = "You are not authorized to perform this action."
            redirect_to "#{CmAdmin::Engine.mount_path}/access-denied"
          end
        end
      end
      replace_constant(CmAdmin, "#{@name}Controller", klass)
    end

    def define_pundit_policy(ar_model)
      available_actions = @available_actions
      if available_actions.present?
        klass = Class.new(ApplicationPolicy) do
          include CmAdmin::PermissionHelper

          available_actions.each do |action|
            define_method :"#{action.name}?" do
              return false unless Current.user.respond_to?(:cm_role_id)
              return false if Current.user.cm_role.nil?
              return false if CmCurrent.user_permissions.empty?

              has_access_to?(ar_model, action)
            end
          end
        end
      end
      policy = replace_constant(CmAdmin, "#{ar_model.name}Policy", klass)

      available_actions.each do |action|
        next if %w[custom_action_modal custom_action create update].include?(action.name)

        klass = Class.new(policy) do
          def initialize(user, scope)
            @user = user
            @scope = scope
          end

          define_method :resolve do
            permission = find_permission_by(ar_model, action)
            model_config = CmAdmin::Model.find_by(name: ar_model.name)

            CmAdmin::PermissionScopes.resolve(scope, permission, model: model_config, action_name: action.name)
          end

          private

          attr_reader :user, :scope
        end
        replace_constant(CmAdmin, "#{ar_model.name}Policy#{action.name.classify}Scope", klass)
        replace_constant(policy, "#{action.name.classify}Scope", klass)
      end
    end

    private

    def permission_scope_name(entry)
      case entry
      when Hash
        entry[:scope_name] || entry["scope_name"]
      when String, Symbol
        entry
      end
    end

    def permission_scope_action(action_name)
      return action_name if action_name.is_a?(CmAdmin::Models::Action)
      return if action_name.blank?

      available_actions.find { |action| action.name.to_s == action_name.to_s }
    end

    def replace_constant(namespace, name, value)
      namespace.send(:remove_const, name) if namespace.const_defined?(name, false)
      namespace.const_set(name, value)
    end
  end
end
