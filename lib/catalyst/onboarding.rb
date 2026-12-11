require "yaml"
require "catalyst/onboarding/definition"

module Catalyst
  # Guided tours, one per onboardings/<key>/onboarding.yml: the engine's own, plus the app's.
  module Onboarding
    ENGINE_ROOT = File.expand_path("../../onboardings", __dir__)

    class << self
      # Only tours whose page this app has.
      def all = definitions.select { |_key, definition| definition.available? }

      def find(key) = all[key.to_s]

      def permitted = all.values.select(&:permitted?)

      def definitions = engine_definitions.merge(app_definitions)

      def engine_definitions = @engine_definitions ||= load_folder(ENGINE_ROOT, :engine)

      # Read again on every call in development, so edits show without a restart.
      def app_definitions
        return load_folder(Rails.root.join("onboardings"), :app) if Rails.env.development?

        @app_definitions ||= load_folder(Rails.root.join("onboardings"), :app)
      end

      private

      def load_folder(root, source)
        Dir.glob(File.join(root, "*", "onboarding.yml")).sort.to_h do |file|
          key = File.basename(File.dirname(file))
          [key, Definition.new(key, YAML.safe_load_file(file), source:)]
        end
      end
    end
  end
end
