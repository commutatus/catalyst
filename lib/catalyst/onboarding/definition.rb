module Catalyst
  module Onboarding
    # One onboardings/<key>/onboarding.yml.
    class Definition
      KEYS = %w[title description path category steps].freeze
      STEP_KEYS = %w[title target description click_on_next].freeze

      attr_reader :key, :title, :description, :path, :category, :steps, :source

      def initialize(key, data, source: :app)
        @key = key.to_s
        @source = source
        check_keys!(data, KEYS)
        @title = data["title"] || @key.titleize
        @description = data["description"]
        @path = data["path"].presence || raise(Catalyst::Error, "Onboarding #{@key}: `path` is missing")
        @category = data["category"] || "General"
        @steps = Array(data["steps"]).map { |step| build_step(step) }
        raise Catalyst::Error, "Onboarding #{@key}: add at least one step" if @steps.empty?
      end

      # Engine tours arrive with gem upgrades, so only the app's own get a New badge.
      def announce? = source == :app

      def announce_to?(progress) = announce? && !progress&.completed_at && !progress&.dismissed_at

      # The page the tour runs on: a ct_* route helper, an app route helper or a literal path.
      def resolved_path
        return @resolved_path if defined?(@resolved_path)

        @resolved_path = if path.start_with?("/")
          path
        else
          Rails.application.try(:reload_routes_unless_loaded) # routes load lazily in development
          routes = path.start_with?("ct_") ? Catalyst::Engine.routes.url_helpers : Rails.application.routes.url_helpers
          routes.public_send(path) if routes.respond_to?(path)
        end
      rescue ActionController::UrlGenerationError
        @resolved_path = nil
      end

      def available? = resolved_path.present?

      def permitted?
        return true unless path.start_with?("ct_")

        route = Rails.application.routes.recognize_path(resolved_path)
        model = Catalyst::Model.find_by_singular_route_key(route[:controller].split("/").last)
        return true unless model # not a model page: nothing is policy-gated there

        Catalyst::Authorization.allowed?(model.name, model.ar_model, route[:action].to_sym)
      rescue ActionController::RoutingError # a page the app can't serve: hide the tour, don't break the sidebar
        false
      end

      def tour_path = "#{resolved_path}#{resolved_path.include?("?") ? "&" : "?"}ct_tour=#{ERB::Util.url_encode(key)}"

      private

      def build_step(step)
        check_keys!(step, STEP_KEYS)
        raise Catalyst::Error, "Onboarding #{key}: every step needs a title and a target" if step["title"].blank? || step["target"].blank?

        step.symbolize_keys
      end

      # A misspelled key would otherwise be ignored without a word.
      def check_keys!(data, allowed)
        raise Catalyst::Error, "Onboarding #{key}: expected a mapping" unless data.is_a?(Hash)

        unknown = data.keys - allowed
        raise Catalyst::Error, "Onboarding #{key}: unknown keys #{unknown.join(", ")}" if unknown.any?
      end
    end
  end
end
