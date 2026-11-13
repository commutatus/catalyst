module CmAdmin
  module Charts
    # Looks up an ECharts theme by name. A theme is the JSON file the ECharts theme builder exports
    # (https://echarts.apache.org/en/theme-builder.html), saved as `<name>.json` in the host app's
    # `config/cm_admin/chart_themes/`. Themes bundled with CmAdmin are the fallback.
    class Theme
      BUNDLED_PATH = CmAdmin::Engine.root.join("config/chart_themes")
      HOST_DIRECTORY = "config/cm_admin/chart_themes".freeze
      DEFAULT = "cm_admin".freeze

      class << self
        # The name a chart is drawn with: the default theme when none is given (nil), and no theme for false.
        def name_for(theme)
          (theme.nil? ? DEFAULT : theme).presence&.to_s
        end

        def find(name)
          return if name.blank?

          name = name.to_s
          return cache[name] if cache.key?(name)

          definition = read(name)
          cache[name] = definition unless Rails.env.development?
          definition
        end

        def names
          search_paths.flat_map { |path| path.glob("*.json") }.map { |file| file.basename(".json").to_s }.uniq.sort
        end

        def reset!
          @cache = {}
        end

        private

        def cache
          @cache ||= {}
        end

        def read(name)
          file = search_paths.map { |path| path.join("#{name}.json") }.find(&:file?) if name.match?(/\A[\w-]+\z/)
          raise ArgumentError, "Unknown chart theme #{name.inspect}. Available themes: #{names.join(", ")}" unless file

          JSON.parse(file.read)
        end

        def search_paths
          [Rails.root.join(HOST_DIRECTORY), BUNDLED_PATH]
        end
      end
    end
  end
end
