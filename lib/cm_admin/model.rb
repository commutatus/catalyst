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
require 'pagy'
require 'axlsx'
require 'cocoon'
require 'pundit'
require 'local_time'
require 'csv_importer'

module CmAdmin
  class Model
    include Pagy::Backend
    include Models::Blocks
    include Models::DslMethod
    include CmAdmin::Engine.routes.url_helpers

    attr_accessor :available_actions, :actions_set, :available_fields, :additional_permitted_fields,
                  :current_action, :params, :filters, :available_tabs, :icon_name, :bulk_actions, :display_name,
                  :policy_scopes, :override_policy, :alerts, :sort_columns, :default_sort_column, :default_sort_direction,
                  :default_sort_datatype, :default_scopes, :comments_tab

    attr_reader :name, :ar_model, :is_visible_on_sidebar, :importer

    def initialize(entity, &block)
      @name = entity.name
      @display_name = entity.name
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
      default_sort_columns
      @default_sort_direction ||= 'desc'
      instance_eval(&block) if block_given?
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
        @available_actions << CmAdmin::Models::Action.new(name: act.to_s, verb: action_defaults[:verb], path: action_defaults[:path])
      end
      @actions_set = true
    end

    def comments_tab=(config_hash)
      action = CmAdmin::Models::Action.new(name: 'comments', verb: 'get', path: ':id/comments', partial: 'cm_admin/main/comments',
                                           layout_type: 'cm_association_index', action_type: :tab, display_type: :page,
                                           model_name: name, associated_model_name: 'CmComment')
      @available_actions << action
      @available_tabs << CmAdmin::Models::Tab.new('Comments', 'comments', nil, true)
      @comments_tab = config_hash.with_indifferent_access
    end

    def importable(class_name:, importer_type:, sample_file_path: nil, route_type: :collection, display_if: nil, page_configuration: {}, page_title: nil, page_description: nil, display_name: nil, submit_text: nil, &block)
      @importer = CmAdmin::Models::Importer.new(class_name:, importer_type:, sample_file_path:, route_type:, display_if:, page_configuration:)
      
      # Extract values from page_configuration for backward compatibility
      page_title = page_configuration[:title] || 'Import'
      page_description = page_configuration[:description] || 'Import'
      display_name = page_configuration[:body_title] || 'Import'
      notes_title = page_configuration[:notes_title] || 'Important Instructions'
      notes_partial = page_configuration[:notes_partial] || 'cm_admin/main/default_import_notes'
      @submit_text = page_configuration[:submit_text] || 'Import'
      
      # Create import action
      import_action = CmAdmin::Models::Action.find_by(self, name: 'cm_import')
      unless import_action
        path = route_type == :collection ? 'import' : ':id/import'
        import_action = CmAdmin::Models::Action.new(
          name: 'import',
          verb: :get,
          path: path,
          action_type: :default,
          display_type: :page,
          model_name: name,
          route_type: route_type,
        )
        @available_actions << import_action
      end
      
      # Save previous action to restore later
      previous_action = @current_action
      
      @current_action = import_action
      @current_action.set_values(display_name, page_title, page_description, nil, nil)
      @current_action.display_if = display_if || ->(_) { true }
      @current_action.route_type = route_type

      cm_section ' ' do
        alert_box header: notes_title, partial: notes_partial
        form_field :import_file, input_type: :single_file_upload, label: 'Import File', is_required: true
      end
      
      # Execute custom block if provided
      instance_eval(&block) if block_given?
      
      # Restore previous action
      @current_action = previous_action
    end
    
    # DSL method for defining the import form structure
    def form(&block)
      return unless @current_action&.name == 'import'
      instance_eval(&block)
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
      @display_name != @name ? @display_name : @name.titleize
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

    # Shared between export controller and resource controller
    def filter_params(params)
      # OPTIMIZE: Need to check if we can permit the filter_params in a better way
      date_columns = filters.select { |x| x.filter_type.eql?(:date) }.map(&:db_column_name)
      range_columns = filters.select { |x| x.filter_type.eql?(:range) }.map(&:db_column_name)
      single_select_columns = filters.select { |x| x.filter_type.eql?(:single_select) }.map(&:db_column_name)
      multi_select_columns = filters.select { |x| x.filter_type.eql?(:multi_select) }.map { |x| Hash["#{x.db_column_name}", []] }

      if params[:filters]
        permitted_params = params.require(:filters).permit(:search, date: date_columns, range: range_columns, single_select: single_select_columns,
                                                                    multi_select: multi_select_columns)
      end
      permitted_params = permitted_params&.to_h&.with_indifferent_access
      return permitted_params if params[:clear_filters].present?

      apply_default_filters(permitted_params)
    end

    def default_filters
      default_filter_params = {}
      filters.each do |filter|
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

    private

    def apply_default_filters(permitted_params)
      defaults = default_filters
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
            redirect_to CmAdmin::Engine.mount_path + '/access-denied'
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
            define_method "#{action.name}?".to_sym do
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
