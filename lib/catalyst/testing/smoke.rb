require "catalyst/testing/paths"
require "catalyst/testing/error_collector"

module Catalyst
  module Testing
    module Smoke
      Page = Struct.new(:ct_model, :action, :kind, :widget_id) do
        def needs_record? = kind == :modal || (kind == :action && Paths.member?(action))

        alias_method :member?, :needs_record?

        # An empty table renders no columns, so an index without a record would pass without testing anything.
        def lists_records? = kind == :action && action.name == "index"

        def id = [action_id, widget_id].compact.join("/")

        def action_id = "#{ct_model.name}##{action.name}"

        def turbo_stream? = kind == :modal

        def path(record = nil)
          case kind
          when :modal then Paths.modal(ct_model, action, record)
          when :widget then Paths.dashboard_widget(ct_model, action, widget_id)
          when :import_form then Paths.import_form(ct_model)
          else Paths.action(ct_model, action, record)
          end
        end

        def matches?(patterns)
          Array(patterns).any? { |pattern| [id, action_id, ct_model.name].any? { |name| pattern === name } }
        end
      end

      class WidgetIds
        include Catalyst::ViewHelpers::WidgetHelper

        def initialize(ct_model, action)
          @model = ct_model
          @current_action = action
        end

        def ids = dashboard_widgets.map { |widget| dashboard_widget_id(widget) }
      end

      PAGE_ACTIONS = %w[index new show edit history].freeze
      CUSTOM_PAGE_DISPLAY_TYPES = %w[page form_page].freeze
      MODAL_DISPLAY_TYPES = %w[modal form_modal].freeze

      class << self
        def pages_for(ct_model)
          ct_model.available_actions.flat_map { |action| pages_for_action(ct_model, action) }
        end

        def capture_errors
          collector = ErrorCollector.new.start
          yield
          collector.errors
        ensure
          collector.stop
        end

        private

        def pages_for_action(ct_model, action)
          if dashboard?(action)
            widgets = WidgetIds.new(ct_model, action).ids.map { |widget_id| Page.new(ct_model, action, :widget, widget_id) }
            [Page.new(ct_model, action, :action), *widgets]
          elsif action.name == "import"
            ct_model.importer ? [Page.new(ct_model, action, :import_form)] : []
          elsif modal?(action)
            [Page.new(ct_model, action, :modal)]
          elsif page?(action)
            [Page.new(ct_model, action, :action)]
          else
            []
          end
        end

        def dashboard?(action) = action.action_type.to_s == "dashboard"

        def modal?(action)
          action.action_type.to_s == "custom" && MODAL_DISPLAY_TYPES.include?(action.display_type.to_s)
        end

        def page?(action)
          return false unless action.verb.to_s == "get"
          return true if PAGE_ACTIONS.include?(action.name)
          return action.name.present? if action.action_type.to_s == "tab"

          action.action_type.to_s == "custom" && CUSTOM_PAGE_DISPLAY_TYPES.include?(action.display_type.to_s)
        end
      end
    end
  end
end
