module Catalyst
  module HotwireNative
    # Builds the path configuration a Hotwire Native app loads: the tab bar from the signed-in user's
    # sidebar, and rules that open every form page as a native modal.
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

      MAX_TABS = 5

      attr_reader :platform, :navigation, :models, :mount_path

      # `navigation` is the signed-in user's sidebar (`navigation_entries`); leave it out for a signed-out caller.
      def initialize(platform:, navigation: nil, models: Catalyst.config.catalyst_models, mount_path: Catalyst::Engine.mount_path)
        raise ArgumentError, "Unknown Hotwire Native platform: #{platform}" unless PLATFORMS.include?(platform.to_s)

        @platform = platform.to_s
        @navigation = navigation
        @models = models
        @mount_path = mount_path
      end

      # A signed-out caller only learns how to show the sign-in pages: no tabs and no model paths.
      def as_json(*)
        rules = [{patterns: [".*"], properties: DEFAULT_PROPERTIES[platform]}]
        rules << {patterns: modal_patterns, properties: MODAL_PROPERTIES[platform]} if navigation

        {settings: {tabs:}, rules:}
      end

      private

      # A tab bar holds five tabs at most: the sidebar's first four links, then the More page, which lists
      # the whole sidebar. It is there for a short sidebar too, as the only place the app offers sign-out.
      def tabs
        return [] unless navigation

        tab_links.first(MAX_TABS - 1).map { |link| tab(link) } << more_tab
      end

      # The sidebar's links in the order it shows them, a group's links in the group's place.
      # A tab loads its page from the app's server, so links to other sites are left to the More page.
      def tab_links
        navigation.to_a.flat_map { |entry| entry[:children].presence || [entry] }
          .select { |link| link[:path].to_s.match?(%r{\A/(?!/)}) }
          .uniq { |link| link[:path] }
      end

      def tab(link)
        {title: link[:title], path: link[:path], icon: TabIcon.for(link[:icon], platform), image: FontAwesomeIcon.parse(link[:icon])&.image_name}.compact
      end

      def more_tab
        {
          title: I18n.t("catalyst.hotwire_native.more", default: "More"),
          path: "#{mount_path}/hotwire_native/menu",
          icon: TabIcon::MORE.fetch(platform.to_sym)
        }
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
        "#{mount_path}/#{model.route_key}"
      end
    end
  end
end
