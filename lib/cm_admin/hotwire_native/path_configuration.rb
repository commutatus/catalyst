module CmAdmin
  module HotwireNative
    # Builds the path configuration a Hotwire Native app loads on launch: the tab bar from each
    # model's `mobile_tab`, and rules that open every form page as a native modal.
    class PathConfiguration
      PLATFORMS = %w[ios android].freeze

      DEFAULT_PROPERTIES = {
        "ios" => {context: "default", pull_to_refresh_enabled: true},
        "android" => {context: "default", uri: "hotwire://fragment/web", pull_to_refresh_enabled: true}
      }.freeze

      MODAL_PROPERTIES = {
        "ios" => {context: "modal", pull_to_refresh_enabled: false},
        "android" => {context: "modal", uri: "hotwire://fragment/web/modal/sheet", pull_to_refresh_enabled: false}
      }.freeze

      attr_reader :platform, :models, :mount_path

      def initialize(platform:, models: CmAdmin.config.cm_admin_models, mount_path: CmAdmin::Engine.mount_path)
        raise ArgumentError, "Unknown Hotwire Native platform: #{platform}" unless PLATFORMS.include?(platform.to_s)

        @platform = platform.to_s
        @models = models
        @mount_path = mount_path
      end

      def as_json(*)
        {
          settings: {tabs:},
          rules: [
            {patterns: [".*"], properties: DEFAULT_PROPERTIES[platform]},
            {patterns: modal_patterns, properties: MODAL_PROPERTIES[platform]}
          ]
        }
      end

      private

      def tabs
        tab_models.map do |model|
          tab = model.mobile_tab_config
          {title: tab.title.presence || model.formatted_name.pluralize, path: model_path(model), icon: tab.icon(platform)}
        end
      end

      # Tabs without a position keep the order the models were declared in, after the positioned ones.
      def tab_models
        models.select(&:mobile_tab_config).each_with_index.sort_by do |model, index|
          position = model.mobile_tab_config.position
          [position ? 0 : 1, position.to_i, index]
        end.map(&:first)
      end

      def modal_patterns
        models.flat_map do |model|
          model.available_actions.select { |action| form_page?(action) }.map do |action|
            "^#{Regexp.escape(model_path(model))}/#{form_path(action).gsub(/:\w+/, "[^/]+")}$"
          end
        end.uniq
      end

      def form_page?(action)
        return false unless action.verb.to_s == "get"

        %w[new edit import].include?(action.name) || action.display_type == :form_page
      end

      # Member imports post to ":id/import", but their form is always served from "import".
      def form_path(action)
        (action.name == "import") ? "import" : action.path.to_s
      end

      def model_path(model)
        "#{mount_path}/#{model.name.tableize}"
      end
    end
  end
end
