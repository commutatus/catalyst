require_relative "constants"
require_relative "models/action"
require_relative "models/importer"
require_relative "models/custom_action"
require_relative "models/bulk_action"
require_relative "models/nested_field"
require_relative "models/field"
require_relative "models/fetch_config"
require_relative "models/form_field"
require_relative "models/reusable_blocks"
require_relative "models/dynamic_option"
require_relative "models/blocks"
require_relative "models/column"
require_relative "models/filter"
require_relative "models/sort"
require_relative "models/export"
require_relative "models/section"
require_relative "models/row"
require_relative "models/dynamic_form"
require_relative "models/calendar_month"
require_relative "models/tab"
require_relative "models/dsl_method"
require_relative "models/alert"
require_relative "models/widget_data_source"
require_relative "models/chart"
require_relative "models/metric_card"
require_relative "models/table"
require_relative "models/step"
require_relative "models/state_machine_dsl"

require "pagy"
require "axlsx"
require "local_time"
require "csv_importer"
require "dry-validation"
require "blueprinter"

module Catalyst
  class Model
    include Pagy::Backend
    include Models::Blocks
    include Models::DslMethod
    include Models::StateMachineDsl
    include Catalyst::Engine.routes.url_helpers

    MCP_ALL_ACTIONS = DslConstants::MCP_ALL_ACTIONS
    MCP_DEFAULT_ACTIONS = %i[list get aggregate].freeze
    CONFIG_OPTION_NOT_SET = Object.new.freeze

    attr_accessor :available_actions, :actions_set, :available_fields, :filters,
      :available_tabs, :bulk_actions, :alerts, :sort_columns, :tables
    attr_writer :additional_permitted_fields, :icon_name, :display_name, :visible_on_sidebar,
      :global_search_fields, :mcp_enabled, :description

    attr_reader :name, :ar_model, :importer

    def initialize(entity, &)
      @name = entity.name
      @display_name = self.class.singular_route_key_for(entity.name).titleize
      @ar_model = entity
      @visible_on_sidebar = true
      @icon_name = "fa fa-th-large"
      @available_actions ||= []
      @bulk_actions ||= []
      @additional_permitted_fields ||= []
      @current_action = nil
      @available_tabs ||= []
      @available_fields ||= {index: [], show: [], edit: [], new: [], import: []}.with_indifferent_access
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
      build_state_machines
      define_controller
    end

    def custom_actions_for(placement)
      available_actions.select { |action| action.shown_in?(placement) }
    end

    def routing_actions
      available_actions.sort_by { |action| [action.path.to_s.start_with?(":") ? 1 : 0, action.name] }
    end

    class << self
      def find_by(search_hash)
        Catalyst.config.catalyst_models.find { |x| x.name == search_hash[:name] }
      end

      def find_by_singular_route_key(singular_route_key)
        Catalyst.config.catalyst_models.find { |model| model.singular_route_key == singular_route_key.to_s }
      end

      # Runs once the host's models are loaded (see engine.rb), not in kanban_view: a model can be initialized
      # while its class body is still loading, before its enum is declared.
      def validate_kanban_columns!
        Catalyst.config.catalyst_models.each do |model|
          model.available_actions.select(&:kanban?).each { |action| model.kanban_enum_column(action) }
        end
      end

      def delete_entity(entity_name)
        Catalyst.config.catalyst_models.delete_if { |x| x.name == entity_name }
      end

      # Renamed engine models keep their Catalyst names here (Catalyst::Role => ct_role), so URLs and route
      # helpers don't change.
      def singular_route_key_for(class_name)
        name_for(class_name).singular
      end

      # Rails' route_key adds "_index" to uncountable names (equipment_index), which would change existing
      # URLs; admin route helpers are prefixed (ct_index_, ct_show_), so they don't clash without it.
      def route_key_for(class_name)
        name_for(class_name).plural
      end

      def constant_name_for(class_name)
        kept_name_for(class_name).delete(":")
      end

      # Accepts a class name (Catalyst::Role), its underscored path (catalyst/role) or a route name.
      def kept_name_for(class_name)
        name = class_name.to_s
        name = name.camelize if name.match?(/\A[a-z]/)
        Catalyst::Upgrade::LegacyNames.kept_name(name).to_s
      end

      # MCP tools drop the Catalyst:: prefix (role_list) unless a host model already uses that name,
      # in which case the engine's tools become catalyst_role_list.
      def mcp_name_for(class_name)
        class_name = class_name.to_s
        return singular_route_key_for(class_name) unless class_name.start_with?("Catalyst::")

        base = class_name.delete_prefix("Catalyst::").underscore.tr("/", "_")
        host_names = Catalyst.config.catalyst_models.reject { |model| model.name.start_with?("Catalyst::") }.map(&:singular_route_key)
        host_names.include?(base) ? "catalyst_#{base}" : base
      end

      private

      # Rails' naming rules (Billing::Invoice => billing_invoice), from the class name rather than its
      # model_name, which hosts override, for example so STI subclasses share their parent's routes.
      def name_for(class_name)
        ActiveModel::Name.new(nil, nil, kept_name_for(class_name))
      end
    end

    def singular_route_key
      self.class.singular_route_key_for(name)
    end

    def route_key
      self.class.route_key_for(name)
    end

    def constant_name
      self.class.constant_name_for(name)
    end

    def mcp_name
      self.class.mcp_name_for(name)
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

      action = Catalyst::Models::Action.new(name: "comments", verb: "get", path: ":id/comments", partial: "catalyst/main/comments",
        layout_type: "ct_association_index", action_type: :tab, display_type: :page,
        model_name: name, associated_model_name: "Catalyst::Comment")
      @available_actions << action
      @available_tabs << Catalyst::Models::Tab.new(value[:tab_name].presence || "Comments", "comments", nil, true, group_name: value[:group_name])
      @comments_tab = value.with_indifferent_access
    end

    def policy_scopes(value = CONFIG_OPTION_NOT_SET)
      return @policy_scopes if value.equal?(CONFIG_OPTION_NOT_SET)

      @policy_scopes = ([{display_name: "Full Access", scope_name: "all"}] + value).uniq
    end

    def permission_scope_options(action)
      if action.name == "rich_text_templates"
        return Constant.ct_prompt_category.map { |category| ["#{category.name} Only", "#{category.name.downcase}_only"] } + [%w[All all]]
      end

      scopes = action.tab_action? ? Catalyst::Model.find_by(name: action.associated_model_name)&.policy_scopes : policy_scopes
      scopes.to_a.map { |scope| [scope[:display_name], scope[:scope_name]] }.uniq
    end

    def default_scopes(value = CONFIG_OPTION_NOT_SET)
      return @default_scopes if value.equal?(CONFIG_OPTION_NOT_SET)

      @default_scopes = Array(value)
    end

    def additional_permitted_fields(value = CONFIG_OPTION_NOT_SET)
      return @additional_permitted_fields if value.equal?(CONFIG_OPTION_NOT_SET)

      self.additional_permitted_fields = value
    end

    def override_policy(*)
      raise Catalyst::Error, "#{name}: override_policy was removed. Access to every model now comes from roles and permissions, " \
        "so delete override_policy and its policy class, and grant the access through a role."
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
      acts = Catalyst::DEFAULT_ACTIONS.keys
      acts &= ([] << only).flatten if only.present?
      acts -= ([] << except).flatten if except.present?
      acts = drop_history_without_paper_trail(acts, explicitly_requested: Array(only).include?(:history))

      acts.each do |act|
        action_defaults = Catalyst::DEFAULT_ACTIONS[act]
        action = Catalyst::Models::Action.new(name: act.to_s, verb: action_defaults[:verb], path: action_defaults[:path])
        if action.name == "destroy"
          action.display_name = "Delete"
          action.icon_name = "fa fa-trash"
          action.confirmation_text = "Delete"
          action.page_title = "Delete #{singular_route_key.singularize.titleize}"
          action.page_description = "Are you sure you want to delete this #{singular_route_key.singularize.titleize}?"
        end
        @available_actions << action
      end
      @actions_set = true
    end

    def find_action(name)
      available_actions.find { |action| action.name == name.to_s }
    end

    # Only the enum the DSL configured is grouped on: a column name from the request would reach the SQL.
    def kanban_enum_column(action)
      column = action.kanban_attr[:column_name].to_s
      return column if ar_model.defined_enums.key?(column)

      raise ArgumentError, "kanban_view column #{column.inspect} must be an enum on #{name}"
    end

    # Filters belong to an action; the search filter spans several columns, so it is found by its type.
    def find_filter(name, action: "index")
      Array(find_action(action)&.filters).compact.find do |filter|
        (filter.filter_type == :search) ? name.to_s == "search" : filter.db_column_name.to_s == name.to_s
      end
    end

    def paper_trail_enabled?
      @ar_model.method_defined?(:versions)
    end

    def mcp_actions(only: [], except: [])
      @mcp_enabled = true
      @mcp_only = Array(only).map(&:to_sym).presence
      @mcp_except = Array(except).map(&:to_sym)
    end

    def available_mcp_actions
      standard = @mcp_only ? (MCP_ALL_ACTIONS & @mcp_only) : MCP_DEFAULT_ACTIONS.dup
      standard |= mcp_exposable_action_names & @mcp_only.to_a
      standard - @mcp_except.to_a
    end

    def mcp_exposable_actions
      available_actions.select { |action| mcp_exposable_action?(action) }
    end

    def mcp_submit_action_for(action)
      return if action.display_type != :form_page

      Catalyst::Models::Action.find_by(self, name: "#{action.name}_update")&.then { |a| a if a.code_block.present? }
    end

    def importable(class_name:, importer_type:, sample_file_path: nil, route_type: :collection, display_if: nil, page_configuration: {},
      page_title: nil, page_description: nil, display_name: nil, &)
      @importer = Catalyst::Models::Importer.new(class_name:, importer_type:, sample_file_path:, route_type:, display_if:, page_configuration:)
      page_title ||= page_configuration[:title] || "Import #{formatted_name}"
      page_description ||= page_configuration[:description] || "Import files by uploading a CSV or Excel file."
      @submit_button_text ||= page_configuration[:submit_button_text] || "Import"
      previous_action = @current_action
      @current_action = Catalyst::Models::Action.find_by(self, name: "import")
      unless @current_action
        path = (route_type == :collection) ? "import" : ":id/import"
        @current_action = Catalyst::Models::Action.new(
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
        section "Import Data" do
          form_field :import_file, input_type: :single_file_upload, label: false, is_required: true
          form_field :associated_model_id, input_type: :hidden if route_type == :member
          alert_box partial: "catalyst/main/default_import_notes"
        end
      end
      @current_action = previous_action
    end

    def custom_controller_action(action_name, params)
      current_action = Catalyst::Models::Action.find_by(self, name: action_name.to_s)
      return unless current_action

      self.current_action = current_action
      records_source = Catalyst::Authorization.policy_scope(@name, current_action.name, @ar_model)
      ar_object = Catalyst::Authorization.find_record(records_source, params[:id])
      if current_action.child_records
        child_records = ar_object.send(current_action.child_records)
        associated_model = Catalyst::Model.find_by(name: @ar_model.reflect_on_association(current_action.child_records).klass.name)
        associated_ar_object = if child_records.is_a? ActiveRecord::Relation
          filter_by(params, child_records)
        else
          child_records
        end
        return ar_object, associated_model, associated_ar_object
      end
      ar_object
    end

    def mcp_enabled?
      Catalyst.config.mcp_enabled && @mcp_enabled
    end

    def default_sort_columns
      %i[created_at updated_at].each do |column|
        next if @sort_columns.find { |col| col.column == column }
        next unless @ar_model.column_names.include?(column.to_s)

        @sort_columns << Catalyst::Models::Sort.new(column:)
      end
    end

    def params = Catalyst::Current.model_params[name]

    def params=(value)
      Catalyst::Current.model_params[name] = value
    end

    def current_action = Catalyst::Current.model_actions[name]

    def current_action=(action)
      Catalyst::Current.model_actions[name] = action
    end

    def formatted_name
      @display_name.presence || singular_route_key.titleize
    end

    # Finds the column/field configured with `inline_edit:` for the given
    # attribute name, preferring the one declared on `action_name`'s view so
    # the saved value is re-rendered with the definition that was edited.
    def inline_editable_field(field_name, action_name = nil)
      candidates = inline_editable_fields.select { |entry| entry[:name] == field_name.to_s }
      (candidates.find { |entry| entry[:action] == action_name.to_s } || candidates.first)&.dig(:field)
    end

    def inline_edit_action_for(field)
      inline_editable_fields.find { |entry| entry[:field].equal?(field) }&.dig(:action)
    end

    # Whether the given attribute appears on this model's edit form. When the
    # model has no `edit`, the edit form falls back to all attributes, so
    # every field counts as present. When a record is given, the `display_if`
    # of the field and of every section around it is evaluated against it.
    def edit_form_field?(field_name, ar_object = nil)
      return true if edit_form_entries.nil?

      entry = edit_form_entries[field_name.to_s]
      return false if entry.blank?
      return true if ar_object.nil?

      Catalyst::FormDefinition.visible?(entry.conditions, ar_object, ActionController::Parameters.new)
    end

    def model_name
      @display_name.present? ? @display_name : @name
    end

    def filter_params(params, action: nil)
      params = params.with_indifferent_access if params.is_a?(Hash)
      filter_list = (action&.filters || []).compact
      raw_filters = Catalyst::Utils.decode_filter_params(params[:filters])
      permitted_params = extract_permitted_filter_params(raw_filters, filter_list)
      return permitted_params if params[:clear_filters].present?

      apply_default_filters(permitted_params, action:)
    end

    # Keeps only the filter values the given filter definitions declare. Used for filters that arrive encoded in
    # stored parameters (exports) rather than in a request.
    def permitted_filter_params(raw_filters, filter_list)
      extract_permitted_filter_params(raw_filters, Array(filter_list).compact)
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
        when :date, :range, :single_select, :multi_select, :string
          default_filter_params[filter.filter_type.to_s] ||= {}
          default_filter_params[filter.filter_type.to_s][filter.db_column_name.to_s] = value
        end
      end
      default_filter_params.with_indifferent_access
    end

    private

    def mcp_exposable_action_names
      mcp_exposable_actions.map { |action| action.name.to_sym }
    end

    def mcp_exposable_action?(action)
      case action.action_type.to_s
      when "bulk_action"
        action.code_block.present? && action.display_type != :page
      when "custom"
        return false if action.display_type == :page
        return false if action.display_type == :route && action.name.to_s.end_with?("_update")

        action.code_block.present? || mcp_submit_action_for(action).present?
      else
        false
      end
    end

    def extract_permitted_filter_params(permitted_params, filter_list)
      return {} if permitted_params.blank?

      date_columns = extract_filter_columns(filter_list, :date)
      range_columns = extract_filter_columns(filter_list, :range)
      single_select_columns = extract_filter_columns(filter_list, :single_select)
      multi_select_columns = extract_multi_select_columns(filter_list)
      string_columns = extract_filter_columns(filter_list, :string)

      filter_parameters = if permitted_params.is_a?(ActionController::Parameters)
        permitted_params
      else
        ActionController::Parameters.new(permitted_params)
      end
      permitted_params = filter_parameters.permit(:search,
        date: date_columns,
        range: range_columns,
        single_select: single_select_columns,
        multi_select: multi_select_columns,
        string: string_columns)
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
    # Model actions are not defined as methods here: ResourceController resolves them on demand per request.
    def define_controller
      if @available_actions.present?
        klass = Class.new(Catalyst::ResourceController) do
          rescue_from Catalyst::NotAuthorizedError, with: :user_not_authorized

          private

          # Background callers would follow a redirect and read the access-denied page as a success, so they get a 403.
          def user_not_authorized
            message = "You are not authorized to perform this action."
            return render(json: {message:}, status: :forbidden) if request.format.json?
            return render(turbo_stream: turbo_stream.update("ct-flash-container", helpers.toast_message(message, "alert")), status: :forbidden) if request.format.turbo_stream?
            return render(html: helpers.turbo_frame_tag(turbo_frame_request_id) { message }, status: :forbidden) if turbo_frame_request?
            return head(:forbidden) if request.xhr? || !request.format.html? || request.format == Mime::ALL

            flash[:alert] = message
            redirect_to "#{Catalyst::Engine.mount_path}/access-denied"
          end
        end
      end
      replace_constant(Catalyst, "#{constant_name}Controller", klass)
    end

    private

    def inline_editable_fields
      @inline_editable_fields ||= available_fields.flat_map do |action_name, entities|
        Array(entities).flat_map { |entity| extract_fields(entity) }
          .select { |field| field.respond_to?(:inline_editable?) && field.inline_editable? }
          .map { |field| {action: action_name.to_s, name: field.field_name.to_s, field:} }
      end
    end

    def edit_form_entries
      return @edit_form_entries if defined?(@edit_form_entries)

      entities = Catalyst::FormDefinition.entities_for(self, :edit)
      @edit_form_entries = if entities.present?
        Catalyst::FormDefinition.new(ar_model, entities, include_partials: true).entries
          .each_with_object({}) { |entry, by_name| by_name[entry.name] ||= entry }
      end
    end

    def extract_fields(entity)
      case entity
      when Catalyst::Models::Section
        fields = entity.section_fields.filter_map { |item| item[:object] if item[:type] == :field }
        fields + entity.rows.flat_map { |row| extract_fields(row) } +
          entity.nested_sections.flat_map { |section| extract_fields(section) }
      when Catalyst::Models::Row
        entity.sections.flat_map { |section| extract_fields(section) } +
          entity.row_fields.flat_map { |field| extract_fields(field) }
      else
        [entity]
      end
    end

    def replace_constant(namespace, name, value)
      namespace.send(:remove_const, name) if namespace.const_defined?(name, false)
      namespace.const_set(name, value)
    end

    def drop_history_without_paper_trail(acts, explicitly_requested:)
      return acts if paper_trail_enabled? || acts.exclude?(:history)

      report_history_without_paper_trail if explicitly_requested
      acts - [:history]
    end

    # Outside development and test, a warning keeps an existing misconfiguration from taking the app down on deploy.
    def report_history_without_paper_trail
      message = "#{@ar_model.name} lists :history in `actions only:` but does not declare `has_paper_trail`. " \
        "Add `has_paper_trail` to the model or remove :history from `actions only:`."
      raise Catalyst::Error, message if Rails.env.local?

      Rails.logger.warn("[catalyst] #{message} The history action has been skipped.")
    end
  end
end
