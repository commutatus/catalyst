require_relative 'constants'
require_relative 'models/action'
require_relative 'models/importer'
require_relative 'models/custom_action'
require_relative 'models/bulk_action'
require_relative 'models/nested_field'
require_relative 'models/field'
require_relative 'models/form_field'
require_relative 'models/blocks'
require_relative 'models/column'
require_relative 'models/filter'
require_relative 'models/export'
require_relative 'models/section'
require_relative 'models/row'
require_relative 'models/tab'
require_relative 'models/dsl_method'
require_relative 'models/alert'
require_relative 'models/chart'
require_relative 'models/metric_card'
require_relative 'models/table'

require 'pagy'
require 'axlsx'
require 'pundit'
require 'local_time'
require 'csv_importer'
require 'dry-validation'
require 'blueprinter'

module CmAdmin
  class Model
    include Pagy::Backend
    include Models::Blocks
    include Models::DslMethod
    include CmAdmin::Engine.routes.url_helpers
    MCP_ALL_ACTIONS = %i[list show add create edit update].freeze

    attr_accessor :available_actions, :actions_set, :available_fields, :additional_permitted_fields,
                  :current_action, :params, :filters, :available_tabs, :icon_name, :bulk_actions, :display_name,
                  :policy_scopes, :override_policy, :alerts, :sort_columns, :default_sort_column, :default_sort_direction,
                  :default_sort_datatype, :tables, :default_scopes, :comments_tab, :global_search_fields, :mcp_enabled,
                  :description

    attr_reader :name, :ar_model, :is_visible_on_sidebar, :importer

    def initialize(entity, &)
      @name = entity.name
      @display_name = entity.name.titleize
      @ar_model = entity
      @is_visible_on_sidebar = true
      @icon_name = 'fa fa-th-large'
      @available_actions ||= []
      @bulk_actions ||= []
      @additional_permitted_fields ||= []
      @current_action = nil
      @available_tabs ||= []
      @available_fields ||= { index: [], show: [], edit: [], new: [], import: [] }
      @params = nil
      @override_policy = false
      @filters ||= []
      @policy_scopes ||= [{ display_name: 'Full Access', scope_name: 'all' }]
      @default_scopes ||= []
      @sort_columns ||= []
      @comments_tab ||= {}
      @global_search_fields ||= %i[id created_at updated_at]
      @mcp_enabled = false
      default_sort_columns
      @default_sort_direction ||= 'desc'
      instance_eval(&) if block_given?
      actions unless @actions_set
      $available_actions = @available_actions.dup
      define_controller
      define_pundit_policy(@ar_model) unless @override_policy
    end

    class << self
      def find_by(search_hash)
        CmAdmin.config.cm_admin_models.find { |x| x.name == search_hash[:name] }
      end

      def delete_entity(entity_name)
        CmAdmin.config.cm_admin_models.delete_if { |x| x.name == entity_name }
      end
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

    # Insert into actions according to config block
    def actions(only: [], except: [])
      acts = CmAdmin::DEFAULT_ACTIONS.keys
      acts &= ([] << only).flatten if only.present?
      acts -= ([] << except).flatten if except.present?

      acts.each do |act|
        action_defaults = CmAdmin::DEFAULT_ACTIONS[act]
        action = CmAdmin::Models::Action.new(name: act.to_s, verb: action_defaults[:verb], path: action_defaults[:path])
        if action.name == 'destroy'
          action.display_name = 'Delete'
          action.icon_name = 'fa fa-trash'
          action.confirmation_text = 'Delete'
          action.page_title = "Delete #{@ar_model.name.singularize.titleize}"
          action.page_description = "Are you sure you want to delete this #{@ar_model.name.singularize.titleize}?"
        end
        @available_actions << action
      end
      @actions_set = true
    end

    def comments_tab=(config_hash)
      action = CmAdmin::Models::Action.new(name: 'comments', verb: 'get', path: ':id/comments', partial: 'cm_admin/main/comments',
                                           layout_type: 'cm_association_index', action_type: :tab, display_type: :page,
                                           model_name: name, associated_model_name: 'CmComment')
      @available_actions << action
      @available_tabs << CmAdmin::Models::Tab.new(config_hash[:tab_name].presence || 'Comments', 'comments', nil, true)
      @comments_tab = config_hash.with_indifferent_access
    end

    def importable(class_name:, importer_type:, sample_file_path: nil, route_type: :collection, display_if: nil, page_configuration: {},
                   page_title: nil, page_description: nil, display_name: nil, &)
      @importer = CmAdmin::Models::Importer.new(class_name:, importer_type:, sample_file_path:, route_type:, display_if:, page_configuration:)
      page_title ||= page_configuration[:title] || "Import #{formatted_name}"
      page_description ||= page_configuration[:description] || 'Import files by uploading a CSV or Excel file.'
      @submit_button_text ||= page_configuration[:submit_button_text] || 'Import'
      previous_action = @current_action
      @current_action = CmAdmin::Models::Action.find_by(self, name: 'import')
      unless @current_action
        path = route_type == :collection ? 'import' : ':id/import'
        @current_action = CmAdmin::Models::Action.new(
          name: 'import',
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
        cm_section 'Import Data' do
          form_field :import_file, input_type: :single_file_upload, label: false, is_required: true
          form_field :associated_model_id, input_type: :hidden if route_type == :member
          alert_box partial: 'cm_admin/main/default_import_notes'
        end
      end
      @current_action = previous_action
    end

    def mcp_actions(only: nil, except: nil)
      @mcp_enabled = true
      acts = MCP_ALL_ACTIONS.dup
      acts &= Array(only).map(&:to_sym) if only
      acts -= Array(except).map(&:to_sym) if except
      @mcp_action_list = acts
    end

    def mcp_action_list
      @mcp_action_list ||= build_mcp_action_list
    end

    def build_mcp_action_list
      actions = %i[list show]
      actions << :add if available_fields[:new].any?
      actions << :create if available_fields[:new].any?
      actions << :edit if available_fields[:edit].any?
      actions << :update if available_fields[:edit].any?
      actions
    end

    def mcp_enabled?
      CmAdmin.config.mcp_enabled && @mcp_enabled
    end

    def visible_on_sidebar(visible_option)
      @is_visible_on_sidebar = visible_option
    end

    def set_icon(name)
      @icon_name = name
    end

    def override_pundit_policy(override_status = false)
      @override_policy = override_status
    end

    def set_display_name(name)
      @display_name = name
    end

    def default_sort_columns
      %i[created_at updated_at].each do |column|
        if @ar_model.column_names.include?(column.to_s)
          @sort_columns << { column: column.to_s, display_name: column.to_s.humanize, display_if: ->(_arg) { true } }
        end
      end
      @default_sort_column = @sort_columns.first[:column] if @sort_columns.any?
    end

    def effective_sort_column(ar_object, requested_column = nil)
      visible_columns = @sort_columns.select { |c| c[:display_if].call(ar_object) }
      if requested_column.present?
        requested_hash = visible_columns.find { |c| c[:column] == requested_column }
        return requested_column if requested_hash
      end
      default_hash = visible_columns.find { |c| c[:column] == @default_sort_column }
      return @default_sort_column if default_hash

      visible_columns.first&.dig(:column)
    end

    def permit_additional_fields(fields = [])
      @additional_permitted_fields = fields
    end

    def formatted_name
      @display_name.presence || @name.titleize
    end

    def model_name
      @display_name.present? ? @display_name : @name
    end

    def set_policy_scopes(scopes = [])
      @policy_scopes = ([{ display_name: 'Full Access', scope_name: 'all' }] + scopes).uniq
    end

    def set_default_scope(scopes)
      @default_scopes = Array(scopes)
    end

    def filter_params(params, action: nil)
      filter_list = (action&.filters || []).compact
      date_columns = extract_filter_columns(filter_list, :date)
      range_columns = extract_filter_columns(filter_list, :range)
      single_select_columns = extract_filter_columns(filter_list, :single_select)
      multi_select_columns = extract_multi_select_columns(filter_list)
      if params[:filters]
        permitted_params = params.require(:filters).permit(:search,
                                                           date: date_columns,
                                                           range: range_columns,
                                                           single_select: single_select_columns,
                                                           multi_select: multi_select_columns)
      end
      permitted_params = permitted_params&.to_h&.with_indifferent_access
      return permitted_params if params[:clear_filters].present?

      apply_default_filters(permitted_params, action:)
    end

    def default_filters(action: nil)
      filter_list = (action&.filters || []).compact
      default_filter_params = {}
      filter_list.each do |filter|
        next unless filter.default_value.present?

        value = filter.default_value.call
        case filter.filter_type
        when :search
          default_filter_params['search'] = value
        when :date, :range
          default_filter_params['date'] ||= {}
          default_filter_params['date'][filter.db_column_name.to_s] = value
        when :single_select
          default_filter_params['single_select'] ||= {}
          default_filter_params['single_select'][filter.db_column_name.to_s] = value
        when :multi_select
          default_filter_params['multi_select'] ||= {}
          default_filter_params['multi_select'][filter.db_column_name.to_s] = value
        end
      end
      default_filter_params.with_indifferent_access
    end

    def permittable_fields
      columns = ar_model.columns_hash.map do |_key, ar_adapter|
        ar_adapter.sql_type_metadata.sql_type.ends_with?('[]') ? Hash[ar_adapter.name, []] : ar_adapter.name.to_sym
      end
      columns += ar_model.stored_attributes.values.flatten
      fields = additional_permitted_fields + columns.reject { |i| CmAdmin::REJECTABLE_FIELDS.include?(i) }
      fields += ar_model.reflect_on_all_associations.filter_map do |reflection|
        next if reflection.options[:polymorphic]

        if reflection.class.name.include?('HasOne')
          reflection.name.to_s.gsub('_attachment', '').gsub('rich_text_', '').to_sym
        elsif reflection.class.name.include?('HasMany')
          Hash[reflection.name.to_s.gsub('_attachments', ''), []]
        end
      end
      ar_model.columns.each { |col| fields << col.name.split('_cents') if col.name.include?('_cents') }
      fields
    end

    private

    def extract_filter_columns(filter_list, filter_type)
      filter_list.select { |x| x.filter_type.eql?(filter_type) }.map(&:db_column_name)
    end

    def extract_multi_select_columns(filter_list)
      filter_list.select { |x| x.filter_type.eql?(:multi_select) }.map { |x| { x.db_column_name.to_s => [] } }
    end

    def apply_default_filters(permitted_params, action: nil)
      defaults = default_filters(action:)
      return defaults if permitted_params.blank?

      result = permitted_params.dup
      defaults.each do |filter_type, values|
        if filter_type == 'search'
          result['search'] ||= values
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
      if $available_actions.present?
        klass = Class.new(CmAdmin::ResourceController) do
          include Pundit::Authorization
          rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

          $available_actions.each do |action|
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
            flash[:alert] = 'You are not authorized to perform this action.'
            redirect_to "#{CmAdmin::Engine.mount_path}/access-denied"
          end
        end
      end
      CmAdmin.const_set "#{@name}Controller", klass
    end

    def define_pundit_policy(ar_model)
      if $available_actions.present?
        klass = Class.new(ApplicationPolicy) do
          include CmAdmin::PermissionHelper
          $available_actions.each do |action|
            define_method :"#{action.name}?" do
              return false unless Current.user.respond_to?(:cm_role_id)
              return false if Current.user.cm_role.nil?
              return false if CmCurrent.user_permissions.empty?

              has_access_to?(ar_model, action)
            end
          end
        end
      end
      policy = CmAdmin.const_set "#{ar_model.name}Policy", klass

      $available_actions.each do |action|
        next if %w[custom_action_modal custom_action create update].include?(action.name)

        klass = Class.new(policy) do
          def initialize(user, scope)
            @user = user
            @scope = scope
          end

          define_method :resolve do
            # action_name = Current.request_params.dig("action")
            permission = find_permission_by(ar_model, action)
            if permission.present? && permission.scope_name.present?
              scope.send(permission.scope_name)
            else
              scope.all
            end
          end

          private

          attr_reader :user, :scope
        end
        CmAdmin.const_set "#{ar_model.name}Policy#{action.name.classify}Scope", klass
        policy.const_set "#{action.name.classify}Scope", klass
      end
    end
  end
end
