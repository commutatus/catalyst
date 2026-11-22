module CmAdmin
  module Testing
    # `cm_admin:scss:build` compiles the engine's stylesheets with Dart Sass into the host app's
    # app/assets/builds. Without that build Sprockets resolves them to the engine's SCSS source and
    # tries to compile it itself, which fails (no sassc, or libsass choking on modern CSS). It does
    # so for any asset tag, since checking whether an asset is precompiled compiles the whole
    # precompile list, so every admin page is a 500. Specs that only read the HTML don't need the
    # styles: unbuilt engine stylesheets leave the precompile list and render as an HTML comment.
    module UnbuiltStylesheets
      ENGINE_STYLESHEETS = %w[cm_admin/cm_admin.css cm_admin/cm_session.css].freeze
      SASS_EXTENSIONS = %w[.scss .sass].freeze

      class << self
        def install(app = Rails.application)
          app.config.assets.precompile -= ENGINE_STYLESHEETS.select { |path| unbuilt?(path, app.assets) }
        end

        # Only Sprockets compiling on demand can mistake the SCSS source for the stylesheet.
        def unbuilt?(logical_path, environment)
          return false unless ENGINE_STYLESHEETS.include?(logical_path) && environment.respond_to?(:resolve)

          uri, = environment.resolve(logical_path)
          uri.nil? || uri.to_s.split("?").first.end_with?(*SASS_EXTENSIONS)
        end
      end

      def stylesheet_link_tag(*sources)
        options = sources.extract_options!
        unbuilt, rest = sources.partition { |source| cm_admin_stylesheet_unbuilt?(source) }
        tags = unbuilt.map do |source|
          "<!-- cm-admin: #{source} is not built, run `rails cm_admin:scss:build` -->".html_safe
        end
        tags << super(*rest, options) if rest.any?
        safe_join(tags, "\n")
      end

      private

      def cm_admin_stylesheet_unbuilt?(source)
        return false unless respond_to?(:resolve_assets_with)

        logical_path = "#{source.to_s.delete_suffix(".css")}.css"
        strategies = Array(resolve_assets_with)
        return false if strategies.include?(:manifest) && assets_manifest&.assets&.key?(logical_path)

        strategies.include?(:environment) && UnbuiltStylesheets.unbuilt?(logical_path, assets_environment)
      end
    end
  end
end

CmAdmin::Testing::UnbuiltStylesheets.install if Rails.application.config.respond_to?(:assets)
ActiveSupport.on_load(:action_view) { prepend CmAdmin::Testing::UnbuiltStylesheets }
