require "catalyst/testing/dsl"
require "catalyst/testing/paths"

module Catalyst
  module Testing
    # The one request that shows whether a user may use an action. It carries no real input: the engine
    # authorises before it does the work, so a denied request never reaches the action.
    class AccessProbe
      DEFAULT_ACTIONS = %w[index new show create edit update destroy history].freeze
      PAIRED_ACTIONS = {"new" => "create", "edit" => "update"}.freeze
      PROBED_ACTION_TYPES = %w[custom tab dashboard bulk_action].freeze
      # create and update read the model's params before they authorise, so the key has to be present.
      PLACEHOLDER_PARAMS = {catalyst_access_probe: "1"}.freeze

      attr_reader :cm_model, :action, :record

      class << self
        def actions(cm_model) = cm_model.available_actions.select { |action| probed?(cm_model, action) }

        def probed?(cm_model, action)
          return false if action.name.blank?
          return cm_model.importer.present? if action.name == "import"

          DEFAULT_ACTIONS.include?(action.name) || PROBED_ACTION_TYPES.include?(action.action_type.to_s)
        end

        # The actions a role granted these names can use: the names themselves, plus create with new and update with edit.
        def allowed_names(cm_model, allowed)
          names = (allowed.to_s == "all") ? actions(cm_model).map(&:name) : Array(allowed).map { |name| Dsl.action(cm_model, name).name }
          (names + names.filter_map { |name| PAIRED_ACTIONS[name] }).uniq
        end
      end

      def initialize(target, action_name, record = nil)
        @cm_model = Dsl.model(target)
        @record = record || (target if target.is_a?(ActiveRecord::Base))
        @action = Dsl.action(@cm_model, action_name)
        return if self.class.probed?(@cm_model, @action)

        raise ArgumentError, "#{@cm_model.name} action :#{@action.name} is a built-in endpoint that access checks do not cover"
      end

      def member? = Paths.member?(action)

      def verb
        return :get if action.name == "import"

        action.verb.to_s.downcase.to_sym
      end

      def path
        return Paths.import_form(cm_model) if action.name == "import"

        Paths.action(cm_model, action, record)
      end

      def params
        return {} if verb == :get

        params = {cm_model.name.underscore => PLACEHOLDER_PARAMS}
        params[:selected_ids] = Paths.record_id(record) if action.action_type.to_s == "bulk_action" && record
        params
      end

      def headers = {"Referer" => Paths.action(cm_model, Dsl.action(cm_model, :index))}

      def label = "#{cm_model.name}##{action.name}"
    end
  end
end
