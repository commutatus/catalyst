require_relative "../dsl_constants"
require_relative "actions/blocks"

module Catalyst
  module Models
    class Action
      include Actions::Blocks

      attr_accessor :name, :display_name, :verb, :layout_type, :layout, :partial, :path, :page_title, :page_description,
        :child_records, :is_nested_field, :nested_table_name, :parent, :display_if, :route_type, :code_block,
        :display_type, :action_type, :redirection_url, :icon_name, :icon_style, :scopes, :view_type, :kanban_attr, :calendar_attr,
        :model_name, :redirect_to, :execution_mode, :eager_load_associations, :parent_path, :associated_model_name,
        :alerts, :allow_create_action, :filters, :alert_type, :confirmation_text, :group_name, :relationship_type,
        :show_on_index, :steps, :title_icon, :show_in, :group_icon_name, :group_icon_style, :dynamic, :form_block

      VALID_SORT_DIRECTION = Set[:asc, :desc].freeze
      VALID_DISPLAY_TYPES = DslConstants::DISPLAY_TYPES
      VALID_ACTION_TYPES = DslConstants::ACTION_TYPES
      VALID_ROUTE_TYPES = DslConstants::ROUTE_TYPES

      def initialize(attributes = {}, &block)
        if attributes[:layout_type].present? && attributes[:layout].nil? && attributes[:partial].nil?
          case attributes[:layout_type]
          when "ct_association_index"
            attributes[:layout] = "/catalyst/main/associated_index"
            attributes[:partial] = "/catalyst/main/associated_table"
          when "ct_association_show"
            attributes[:layout] = "/catalyst/main/associated_show"
          end
        end
        set_default_values
        attributes.each do |key, value|
          send(:"#{key}=", value)
        end
        self.associated_model_name = child_records.to_s.classify.presence if associated_model_name.blank?

        validate_arguments

        send(:code_block=, block) if block
      end

      def set_default_values
        self.is_nested_field = false
        self.display_if = ->(_arg) { true }
        self.display_type = :button
        self.action_type = :default
        self.scopes ||= []
        self.icon_name = "fa fa-th-large"
        self.alerts = []
        self.filters = []
        self.icon_style = nil
        self.verb = :get
        self.route_type = nil
        self.view_type = :table
        self.eager_load_associations = []
        self.kanban_attr = {}
        self.calendar_attr = {}
        self.allow_create_action = -> { true }
        self.alert_type = :flash
        self.relationship_type = :has_many
        self.show_on_index = false
        self.steps = []
      end

      def shown_in?(placement)
        return false if action_type.to_s == "bulk_action" || display_type.to_s == "route"
        return show_in.include?(placement.to_sym) unless show_in.nil?

        case placement.to_sym
        when :index_header then route_type.to_s == "collection"
        when :show_header then route_type.to_s == "member"
        when :index_row
          route_type.to_s == "member" && show_on_index && %i[link button modal form_modal].include?(display_type)
        else false
        end
      end

      # Whether display_if allows the action for the record. An action whose condition can't be evaluated isn't offered.
      def offered_for?(record)
        display_if.call(record) ? true : false
      rescue => e
        Catalyst.report_error(e, model: model_name, action: name, record_id: record.try(:id))
        false
      end

      def calendar?
        calendar_attr[:date_field].present?
      end

      def kanban?
        kanban_attr[:column_name].present?
      end

      def has_one?
        relationship_type.to_sym == :has_one
      end

      def has_many?
        relationship_type.to_sym == :has_many
      end

      def import?
        name == "import"
      end

      def export?
        name == "export"
      end

      def dynamic_form? = form_block.present?

      def form_entities(ct_model, record = nil, associated_record = nil)
        return Array(ct_model.available_fields[name.to_sym]) unless dynamic_form?

        if DynamicOption.enabled?(dynamic, record, associated_record)
          DynamicForm.new(self, ct_model, dynamic: true).evaluate(record, associated_record)
        else
          @static_form_entities ||= DynamicForm.new(self, ct_model, dynamic: false).evaluate(nil, nil)
        end
      end

      def progressive?
        steps.present?
      end

      def clamp_step_index(requested_index)
        return 0 if steps.empty?

        index = requested_index.to_i
        return 0 if index.negative? || index >= steps.length

        index
      end

      def set_values(display_name, page_title, page_description, partial, redirect_to = nil, view_type = :table, confirmation_text: nil,
        display_if: nil)
        self.display_name = display_name
        self.page_title = page_title
        self.page_description = page_description
        self.partial = partial
        self.view_type = view_type
        self.redirect_to = redirect_to
        self.confirmation_text = confirmation_text if confirmation_text.present?
        self.display_if = display_if if display_if.present?
      end

      def alert_box(options = {})
        alerts << Catalyst::Models::Alert.new(options)
      end

      def controller_action_name
        if %i[custom tab].include?(action_type)
          "ct_custom_action"
        elsif action_type == :bulk_action
          "ct_bulk_action"
        elsif name == "import"
          "ct_import"
        elsif action_type == :dashboard
          "ct_dashboard"
        elsif parent
          "ct_#{parent}"
        else
          "ct_#{name}"
        end
      end

      def formatted_name
        display_name.presence || name.titleize
      end

      def tab_action?
        %w[tab tab_scoped].include?(action_type.to_s)
      end

      def display_on_permission_page?
        return true if action_type.to_s != "tab_scoped"

        associated_model = Catalyst::Model.find_by(name: associated_model_name)
        return false if associated_model.blank?

        action_to_check = if name.to_s.start_with?("new_")
          "new"
        elsif name.to_s.start_with?("export_")
          "export"
        end
        associated_model.available_actions.any? { |action| action.name == action_to_check }
      end

      class << self
        def find_by(model, search_hash)
          model.available_actions.find { |i| i.name == search_hash[:name] }
        end
      end

      private

      def validate_arguments
        unless VALID_DISPLAY_TYPES.include?(display_type.to_sym)
          raise ArgumentError,
            "Kindly select a valid display type like #{VALID_DISPLAY_TYPES.sort.to_sentence(last_word_connector: ", or ")} instead of #{display_type} for #{name}"
        end
        unless VALID_ACTION_TYPES.include?(action_type.to_sym)
          raise ArgumentError,
            "Kindly select a valid action type like #{VALID_ACTION_TYPES.sort.to_sentence(last_word_connector: ", or ")} instead of #{action_type} for #{name}"
        end
        return unless route_type.present? && VALID_ROUTE_TYPES.exclude?(route_type.to_sym)

        raise ArgumentError,
          "Kindly select a valid route type like #{VALID_ROUTE_TYPES.sort.to_sentence(last_word_connector: ", or ")} instead of #{route_type} for #{name}"
      end
    end
  end
end
