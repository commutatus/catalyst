module Catalyst
  module Upgrade
    module PropshaftMigration
      # Finds what the rewriters leave for a person: [line number, message].
      class Checker
        RUBY_EXTENSIONS = Rewriter::RUBY_EXTENSIONS + %w[.ru .gemfile .gemspec]
        SCRIPT_EXTENSIONS = %w[.js .mjs .jsx .ts .tsx].freeze
        STYLESHEET_EXTENSIONS = %w[.css .scss .sass .less].freeze
        TEMPLATE_EXTENSIONS = Rewriter::TEMPLATE_EXTENSIONS
        COMPILED_ASSET = %r{\A(?:(?:app|lib|vendor)/assets|app/javascript)/.+\.(?:erb|coffee|es6|jst|ejs|hbs|eco|haml|slim|less)\z}
        COMMENT_LINE = {ruby: /\A\s*#/, script: %r{\A\s*(?://(?!=)|\*(?!=))}, template: %r{\A\s*(?:/(?!!)|-#|<%#)}, stylesheet: %r{\A\s*//(?!=)}}.freeze

        PROCESSING_GEMS = %w[coffee-rails coffee-script uglifier terser autoprefixer-rails less-rails compass-rails handlebars_assets ejs
          babel-transpiler sassc react-rails].freeze
        SASS_LIBRARY_GEMS = %w[bootstrap bootstrap-sass font-awesome-sass bourbon foundation-rails].freeze
        PIPELINE_AWARE_GEMS = %w[wicked_pdf inline_svg premailer-rails roadie-rails].freeze

        RUBY_RULES = {
          /\bSprockets\b|["']sprockets[\/"'-]|["']sassc?-rails["']/ => "still uses Sprockets",
          /\bassets\.configure\b/ => "configures the Sprockets environment; Propshaft only has config.assets.compilers",
          /\bassets\.manifest\s*=/ => "sets the Sprockets manifest; Propshaft's setting is config.assets.manifest_path",
          /\bassets\.(?:#{RubyRewriter::DROPPED_SETTINGS.join("|")})\b(?=\s*(?:=|\+=|<<|\.))/ => "has no effect with Propshaft; remove it",
          /\bassets\.paths\b.*node_modules/ => "makes Propshaft publish every file in node_modules; add only the folders you serve",
          /\bassets\.find_asset\b|\bassets\[|\bassets_manifest\b|\bprecompiled_assets\b|\basset_precompiled\?|\bassets\.each_file\b/ =>
            "uses the Sprockets API; read an asset with Rails.application.assets.load_path.find(\"name\")&.content",
          /\bcontext_class\b|\bregister_(?:engine|transformer|preprocessor|postprocessor|compressor|bundle_processor)\b/ =>
            "extends Sprockets; port it to config.assets.compilers or a build step"
        }.freeze
        CATALYST_IMAGE = /(?:image_(?:tag|path|url)|asset_(?:path|url))\b[^\n]*Catalyst::(?:FILE|PREVIEW)_NOT_AVAILABLE_IMAGE_PATH/

        def initialize(index:)
          @index = index
          prefix = Regexp.escape(index.prefix)
          @hardcoded = %r{(?<before>[^\s"'`(]*?)#{prefix}/(?<path>[^\s"'`)]*?\.#{AssetIndex::EXTENSION_PATTERN})(?![\w/.-])}i
          @interpolated = %r{(?<before>[^\s"'`(]*?)#{prefix}/[^\s"'`]*(?:[#$]\{|<%)}
          literals = /(?<list>(?:"[^"\n]*"|'[^'\n]*')(?!\s*(?::|=>))(?:\s*,\s*(?:"[^"\n]*"|'[^'\n]*')(?!\s*(?::|=>)))*)/
          @reference = /(?<![\w:"'-])(?<helper>#{RubyRewriter::HELPERS.join("|")})(?:\s*\(\s*|[ \t]+)#{literals}/
        end

        def check(path, content)
          return [[nil, "needs a preprocessor, which Propshaft doesn't have; convert it to plain CSS or JavaScript"]] if path.match?(COMPILED_ASSET)

          kind = kind(path)
          flags = each_line(content, kind).flat_map do |line, number|
            (common(path, line, kind) + Array(kind && send(:"check_#{kind}", path, line))).uniq.map { |message| [number, message] }
          end
          flags += check_imports(path, content) if kind == :stylesheet
          flags
        end

        # Gems that still bring Sprockets in once the host's own entries are gone.
        def check_lockfile(content)
          gem_name = nil
          content.each_line.with_index(1).filter_map do |line, number|
            gem_name = $1 if line =~ /\A {4}(\S+) \(/
            dependency = line[/\A {6}(\S+)/, 1]
            next unless dependency&.match?(RubyRewriter::SPROCKETS_GEMS) && gem_name && !gem_name.match?(RubyRewriter::SPROCKETS_GEMS)

            [number, "#{gem_name} depends on #{dependency}, so Sprockets stays installed; upgrade or replace #{gem_name}"]
          end
        end

        private

        def kind(path)
          extension = File.extname(path)
          return :ruby if RUBY_EXTENSIONS.include?(extension) || %w[Gemfile Rakefile].include?(File.basename(path))
          return :template if TEMPLATE_EXTENSIONS.include?(extension)
          return :script if SCRIPT_EXTENSIONS.include?(extension)

          :stylesheet if STYLESHEET_EXTENSIONS.include?(extension)
        end

        def each_line(content, kind)
          lines = content.each_line.with_index(1)
          kind ? lines.reject { |line, _| line.match?(COMMENT_LINE.fetch(kind)) } : lines
        end

        def common(path, line, kind)
          messages = []
          messages << "reads public/assets, where file names carry a digest" if line.match?(%r{public/assets/|["']public["'],\s*["']assets["']})
          messages << "names the Sprockets manifest, which Propshaft doesn't use" if line.match?(/\.?sprockets-manifest|assets\/config\/manifest\.js/)
          messages << "runs a Sprockets-only rake task" if line.match?(/\bassets:environment\b/)
          messages << "mentions Sprockets" if kind.nil? && line.match?(/\bsprockets(?:-rails)?\b/i) && messages.empty?
          messages.concat(hardcoded(path, line, kind)) unless kind == :stylesheet
          messages
        end

        def hardcoded(path, line, kind)
          found = line.to_enum(:scan, @hardcoded).map { $~ }.reject { |match| elsewhere?(match[:before]) }
          messages = found.map do |match|
            url = "#{@index.prefix}/#{match[:path]}"
            next "builds #{url} by hand; Propshaft needs the digest, so use an asset helper" if match[:path].match?(/[#$]\{|<%/)
            next "has #{url}, which isn't in the asset folders" unless @index.find(match[:path])

            "has #{url}, which Propshaft only serves with a digest; #{advice(path, kind)}"
          end
          interpolated = line.to_enum(:scan, @interpolated).map { $~ }.reject { |match| elsewhere?(match[:before]) }
          messages << "may build an asset URL by hand; Propshaft needs the digest, so use an asset helper" if messages.empty? && interpolated.any?
          messages
        end

        # app/assets/... is a file path, /cm_admin/assets/... is a route and https://cdn.example.com/assets/... is another server's URL.
        def elsewhere?(before) = before.match?(/[\w.-]\z/)

        def advice(path, kind)
          return "compare with the asset helper's result" if path.start_with?("spec/", "test/")
          return "move the file to public/ and use its path there" if path.start_with?("config/", "public/", "db/")
          return "use RAILS_ASSET_URL(\"/name\") in a .js file that Propshaft serves, or pass the URL from the view" if kind == :script

          "use asset_path"
        end

        def check_ruby(path, line)
          messages = RUBY_RULES.filter_map { |pattern, message| message if line.match?(pattern) }
          messages.concat(gem_messages(line)) if path.match?(/Gemfile|\.gemfile\z|\.gemspec\z/)
          messages + references(path, line) + catalyst_image(line)
        end

        def check_template(path, line) = references(path, line) + catalyst_image(line)

        def check_script(_path, line)
          line.match?(%r{\A\s*(?://|\*|/\*)=\s*(?:require|link|depend_on|stub)}) ? ["has a Sprockets directive, which Propshaft ignores; import the file or pin it in config/importmap.rb"] : []
        end

        def check_stylesheet(path, line)
          if (directive = line[/\A\s*(?:\/?\*|\/\/)=\s*((?:require|link|depend_on|stub|include)\S*(?:\s+[^\s*]+)?)/, 1])
            return ["has `#{directive}`, which does nothing with Propshaft; @import what you still need, then delete the line"]
          end

          urls = line.to_enum(:scan, StylesheetRewriter::URL).map { $~[:path] }.filter_map { |url| check_url(path, url) }
          urls << "uses a Sprockets Sass helper; write url(\"/name\") instead" if line.match?(/(?<![\w$-])#{StylesheetRewriter::ASSET_KINDS}[-_](?:url|path|data[-_]ur[il])\(/o)
          urls
        end

        def check_url(path, url)
          return if url.match?(StylesheetRewriter::EXTERNAL_URL)

          name = url[/\A[^?#]+/]
          return if name.nil? || (name.start_with?("/") && @index.public_file?(name))

          logical_path = name.start_with?("/") ? name.delete_prefix("/") : File.join(@index.stylesheet_directory(path), name).delete_prefix("/")
          logical_path = Pathname(logical_path).cleanpath.to_s
          return if @index.find(logical_path) == logical_path

          suggestion = @index.find(name.sub(%r{\A(?:\.\.?/|/)*(?:assets/)?}, "")) ||
            @index.find(name.sub(%r{\A(?:\.\.?/|/)*(?:assets/)?(?:images|fonts)/}, ""))
          "has url(#{url}), which isn't in the asset folders#{"; did you mean url(\"/#{suggestion}\")?" if suggestion}"
        end

        # Dart Sass has no glob imports; sass-rails added them.
        def check_imports(_path, content)
          content.each_line.with_index(1).filter_map do |line, number|
            [number, "imports a glob, which only sass-rails supports; import each file"] if line.match?(/\A\s*@import\s+["'][^"']*\*/)
          end
        end

        def gem_messages(line)
          name = line[/^\s*(?:gem|\w+\.add_(?:runtime_|development_)?dependency)[\s(]+["']([^"']+)["']/, 1]
          return ["installs #{name}, which brings in Sprockets"] if name&.match?(RubyRewriter::SPROCKETS_GEMS)
          return ["installs #{name}, which only processes assets through Sprockets; remove it if nothing else uses it"] if PROCESSING_GEMS.include?(name)
          return ["installs #{name}; Dart Sass only finds its stylesheets if they are in config.stylesheet_import_paths"] if SASS_LIBRARY_GEMS.include?(name)
          return ["installs #{name}; check that the locked version supports Propshaft"] if PIPELINE_AWARE_GEMS.include?(name)

          []
        end

        def catalyst_image(line)
          return [] unless line.match?(/Catalyst::(?:FILE|PREVIEW)_NOT_AVAILABLE_IMAGE_PATH/) && !line.match?(CATALYST_IMAGE)

          ["uses a Catalyst image constant, which is now an asset name; wrap it in image_path"]
        end

        # Propshaft raises for a missing asset, where Sprockets could fall back to a public path.
        def references(path, line)
          return [] if path.start_with?("spec/", "test/")

          messages = line.to_enum(:scan, @reference).map { $~ }.flat_map do |match|
            names = match[:list].scan(/"([^"]*)"|'([^']*)'/).map { |pair| pair.compact.first }
            names = names.first(1) unless match[:helper].match?(/stylesheet_link_tag|javascript_include_tag|video_tag|audio_tag/)
            names.filter_map { |name| missing_reference(match[:helper], name) }
          end
          messages << "links every stylesheet with Propshaft; name the stylesheet as a string" if line.match?(/\bstylesheet_link_tag[\s(]+:(?:app|all)\b/)
          messages << "uses favicon.ico, which isn't in the asset folders" if line.match?(/\bfavicon_link_tag\b(?!\s*[\w("':@])/) && !@index.find("favicon.ico")
          messages
        end

        def missing_reference(helper, name)
          return if name.empty? || name.match?(%r{\A(?:/|[a-z]+:)|\#\{}i)

          name = name[/\A[^?#]+/].to_s
          extension = {"stylesheet" => ".css", "javascript" => ".js"}[helper[/\A[a-z]+/]]
          name += extension if extension && File.extname(name) != extension
          return if @index.find(name)

          source = @index.stylesheet_source(name) if name.end_with?(".css")
          return "links #{name}, but nothing compiles #{source}; #{build_advice(source)}" if source

          "uses #{name}, which isn't in the asset folders, so Propshaft raises an error"
        end

        def build_advice(source)
          return "convert it to .scss or .css" unless source.end_with?(".scss")

          file = source.delete_prefix("app/assets/stylesheets/")
          return "add \"#{file}\" to config.layout_css_files" unless file.end_with?(".css.scss")

          "rename it to #{file.sub(".css.scss", ".scss")} and add that to config.layout_css_files"
        end
      end
    end
  end
end
