module Catalyst
  # Extensions are actions and dashboards stored in ct_extensions instead of the DSL. Each row is turned into the same
  # objects the DSL builds (Action, Section, Chart...), but only for the current request: they are merged into
  # Catalyst::Model#available_actions and #available_fields while Catalyst::Current says extensions are active, and
  # nothing global is ever changed. Deleting the row removes the extension on the next request.
  #
  # Extensions stay inactive at boot, so route drawing and policy generation only see code-defined actions; the
  # generic routes drawn in config/routes.rb serve every extension.
  module Extensions
    ACTION_PREFIX = "ext_".freeze
    ROUTE_SEGMENT = "ext".freeze
    KEY_FORMAT = /\A[a-z][a-z0-9_]{0,39}\z/

    Overlay = Struct.new(:actions, :fields)
    EMPTY_OVERLAY = Overlay.new([].freeze, {}.freeze).freeze

    class << self
      def kinds
        @kinds ||= {}
      end

      def register_kind(name, klass)
        kinds[name.to_s] = klass
      end

      def kind(name)
        kinds[name.to_s]
      end

      def action_name(key) = "#{ACTION_PREFIX}#{key}"

      def extension_action_name?(name) = name.to_s.start_with?(ACTION_PREFIX)

      def available?
        Catalyst::Extension.table_exists?
      rescue ActiveRecord::ActiveRecordError
        false
      end

      def activate!
        Catalyst::Current.extensions_active = available?
      end

      def active? = Catalyst::Current.extensions_active == true

      def overlay_for(ct_model)
        return unless active?

        overlays = Catalyst::Current.extension_overlays
        return overlays[ct_model.name] if overlays.key?(ct_model.name)

        # Kinds read the model's code-defined actions only, but the guard keeps a kind that reaches for
        # available_actions from recursing into its own overlay.
        overlays[ct_model.name] = EMPTY_OVERLAY
        overlays[ct_model.name] = build_overlay(ct_model)
      end

      def find_action(ct_model, key)
        return if key.blank? || !KEY_FORMAT.match?(key.to_s)

        overlay_action(ct_model, action_name(key))
      end

      # The permission an extension action is checked against, e.g. a form action uses "edit". A name that belongs to
      # a code-defined action is returned unchanged; nil means an extension name with no row, so callers deny it
      # instead of looking for a policy method that never exists.
      def permission_action_name(model_name, action_name)
        name = action_name.to_s
        return name unless extension_action_name?(name)

        ct_model = Catalyst::Model.find_by(name: model_name.to_s)
        return name if code_defined_action?(ct_model, name)

        ct_model && overlay_action(ct_model, name)&.permission_name
      end

      def path_for(action_name, model, record_id = nil, **query)
        singular_key = Catalyst::RouteHelper.route_model_name(model)
        ct_model = Catalyst::Model.find_by_singular_route_key(singular_key)
        return if ct_model.nil? || code_defined_action?(ct_model, action_name.to_s)

        key = action_name.to_s.delete_prefix(ACTION_PREFIX)
        path = [Catalyst::Engine.mount_path, ct_model.route_key, record_id&.to_param, ROUTE_SEGMENT, key].compact.join("/")
        query.present? ? "#{path}?#{query.to_query}" : path
      end

      private

      def overlay_action(ct_model, name) = overlay_for(ct_model)&.actions&.find { |action| action.name == name }

      def code_defined_action?(ct_model, name)
        ct_model&.defined_actions&.any? { |action| action.name == name }
      end

      def build_overlay(ct_model)
        rows = rows_by_model[ct_model.name]
        return EMPTY_OVERLAY if rows.blank?

        rows.each_with_object(Overlay.new([], {}.with_indifferent_access)) do |row, overlay|
          built = row.build_for(ct_model)
          next if built.nil?

          overlay.actions << built.action
          overlay.fields[built.action.name] = built.fields if built.fields
        end
      end

      def rows_by_model
        Catalyst::Current.extension_rows ||= Catalyst::Extension.active.ordered.group_by(&:target_model)
      end
    end
  end
end

require_relative "extensions/field_allowlist"
require_relative "extensions/kinds/base"
require_relative "extensions/kinds/custom_action"
require_relative "extensions/kinds/bulk_action"
require_relative "extensions/kinds/dashboard"

Catalyst::Extensions.register_kind(:custom_action, Catalyst::Extensions::Kinds::CustomAction)
Catalyst::Extensions.register_kind(:bulk_action, Catalyst::Extensions::Kinds::BulkAction)
Catalyst::Extensions.register_kind(:dashboard, Catalyst::Extensions::Kinds::Dashboard)
