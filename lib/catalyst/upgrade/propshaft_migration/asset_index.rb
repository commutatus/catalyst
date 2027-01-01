module Catalyst
  module Upgrade
    module PropshaftMigration
      # Finds assets by the logical path that Propshaft serves them under.
      class AssetIndex
        EXTENSIONS = %w[
          png jpg jpeg gif svg webp avif ico bmp css js mjs map woff woff2 ttf otf eot
          mp4 webm mov mp3 ogg wav pdf csv xlsx docx txt json webmanifest
        ].freeze
        EXTENSION_PATTERN = "(?:#{EXTENSIONS.sort_by { |extension| -extension.length }.join("|")})".freeze
        HOST_FOLDERS = %w[app/assets lib/assets vendor/assets].freeze
        SCRIPT_FOLDERS = %w[app/javascript vendor/javascript].freeze
        SPROCKETS_DIGEST = /-(?:\h{64}|\h{32})(?=\.)/
        STYLESHEET_SOURCES = %w[.scss .sass .css.scss .css.sass .css.erb .scss.erb .css.scss.erb .less].freeze
        # The Catalyst CSS build writes these, so a fresh checkout doesn't have them yet.
        ENGINE_BUILDS = %r{\Acatalyst/(?:(?:application|ct_session|fontawesome)\.css|webfonts/.+|intl-tel-input/.+)\z}

        attr_reader :root, :prefix

        def initialize(root:, asset_paths: [])
          @root = Pathname(root)
          @extra_paths = asset_paths.map { |path| Pathname(path) }
          @prefix = config_sources[/^[^#\n]*\bassets\.prefix\s*=\s*["']([^"']+)["']/, 1] || "/assets"
        end

        def find(logical_path)
          [logical_path, logical_path.sub(SPROCKETS_DIGEST, "")].uniq.find { |path| exist?(path) }
        end

        def public_file?(path) = root.join("public", path.delete_prefix("/")).file?

        def stylesheet_source(logical_path)
          name = logical_path.delete_suffix(".css")
          load_paths.each do |folder|
            STYLESHEET_SOURCES.each do |extension|
              source = folder.join("#{name}#{extension}")
              return relative(source) if source.file?
            end
          end
          nil
        end

        # The folder part of the logical path that the file's CSS is served under.
        def stylesheet_directory(path)
          return "" unless path.end_with?(".css", ".css.erb")

          folder = load_paths.find { |candidate| root.join(path).to_s.start_with?("#{candidate}/") }
          directory = folder ? root.join(path).dirname.relative_path_from(folder).to_s : "."
          (directory == ".") ? "" : directory
        end

        def served_folder?(folder)
          path = relative(folder)
          (HOST_FOLDERS + SCRIPT_FOLDERS).any? { |served| path == served || path.start_with?("#{served}/") }
        end

        private

        def exist?(logical_path)
          return false if logical_path.empty? || logical_path.split("/").include?("..")

          logical_path.match?(ENGINE_BUILDS) || built_stylesheets.include?(logical_path) ||
            load_paths.any? { |folder| folder.join(logical_path).file? }
        end

        def load_paths
          @load_paths ||= begin
            nested = HOST_FOLDERS.flat_map { |folder| root.join(folder).glob("*").select(&:directory?) }
            (nested + SCRIPT_FOLDERS.map { |folder| root.join(folder) } + configured_paths + @extra_paths).uniq
          end
        end

        def configured_paths
          config_sources.scan(/^[^#\n]*assets\.paths\s*(?:<<|\+=)[^\n]*?root\.join\(([^)]*)\)/).map do |(arguments)|
            root.join(*arguments.scan(/["']([^"']+)["']/).flatten)
          end
        end

        def built_stylesheets
          @built_stylesheets ||= begin
            layouts = config_sources.scan(/layout_css_files\b[^\[\n]*\[([^\]]*)\]|layout_css_files\s*<<\s*(["'][^"'\n]+["'])/)
              .flatten.compact.flat_map { |list| list.scan(%r{[\w./-]+\.\w+}) }
            built = layouts.map { |file| "#{File.basename(file, File.extname(file))}.css" }
            built << "application.css" if root.join("app/assets/stylesheets/application.scss").file?
            built.to_set
          end
        end

        def config_sources
          @config_sources ||= root.glob("config/**/*.rb").map { |file| file.read(encoding: "UTF-8").scrub }.join("\n")
        end

        def relative(path) = Pathname(path).relative_path_from(root).to_s
      end
    end
  end
end
