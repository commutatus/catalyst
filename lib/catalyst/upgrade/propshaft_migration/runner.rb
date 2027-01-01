module Catalyst
  module Upgrade
    module PropshaftMigration
      class Runner < Upgrade::Runner
        SCANNED = %w[
          app config lib spec test db/seeds.rb db/seeds vendor/assets gemfiles Gemfile Rakefile config.ru
          public/404.html public/422.html public/500.html public/manifest.json public/site.webmanifest public/browserconfig.xml
        ].freeze
        CHECKED_ONLY = (Upgrade::Runner::CHECKED_ONLY + %w[bin/docker-entrypoint .gitlab-ci.yml .circleci .kamal Capfile app.json nginx.conf]).uniq - %w[Gemfile Rakefile]
        SKIPPED = %r{\A(?:app/assets/builds|config/credentials|config/master\.key)(?:/|\z)|(?:\A|/)node_modules/|[.-]min\.(?:js|css)\z}
        EXTENSIONS = (TEXT_EXTENSIONS + Checker::RUBY_EXTENSIONS + Checker::SCRIPT_EXTENSIONS + Checker::STYLESHEET_EXTENSIONS +
          %w[.html .json .webmanifest .xml .coffee .es6 .jst .ejs .hbs .eco]).uniq.freeze
        EXTENSIONLESS = %w[Gemfile Rakefile].freeze
        MANIFEST = %r{\Aapp/assets/config/(?:.+[-_])?manifest\.js\z}
        LINK_DIRECTIVE = %r{^\s*//=\s*link_(?:tree|directory)\s+(\S+)}

        # asset_paths: the asset folders of the installed gems, so references to their files can be checked.
        def initialize(root:, asset_paths: [])
          super(root:)
          @index = AssetIndex.new(root: @root, asset_paths:)
          @ruby = RubyRewriter.new(index: @index)
          @templates = TemplateRewriter.new(index: @index)
          @stylesheets = StylesheetRewriter.new(index: @index)
          @scripts = ScriptRewriter.new(index: @index)
          @checker = Checker.new(index: @index)
        end

        def changes
          @changes ||= (files - deletions).filter_map do |path|
            next unless text?(path)

            before = read(path)
            next unless before.valid_encoding?

            target, after = rewrite(path, before)
            change = Change.new(from: path, to: target, before:, after:)
            change if change.moved? || change.edited?
          end
        end

        def deletions
          @deletions ||= files.select { |path| path.match?(MANIFEST) && unserved_links(path).empty? }
        end

        def flags
          @flags ||= conflict_flags + syntax_flags + manifest_flags + content_flags + checked_only_flags + lockfile_flags
        end

        # Collects the flags first, as they are read from files that applying deletes.
        def apply!
          flags
          super
        end

        def report(io = $stdout, diff: false, applied: false)
          super
          return unless applied

          io.puts
          io.puts "Next:"
          io.puts "  1. bundle install"
          io.puts "  2. bin/rails assets:clobber, to delete the files Sprockets compiled"
          io.puts "  3. bin/rails catalyst:propshaft again, until nothing is left to change by hand"
          io.puts "  4. bin/rails assets:precompile, then assets:clobber, and check the log for \"Unable to resolve\""
        end

        private

        def title = "Propshaft migration"

        def scanned = SCANNED

        def skipped = SKIPPED

        def moved_directories = []

        def text?(path) = EXTENSIONS.include?(File.extname(path)) || EXTENSIONLESS.include?(path)

        def rewrite(path, content)
          return rewrite_erb_asset(path, content) if path.match?(/\.(?:css|scss|js)\.erb\z/) && path.match?(ScriptRewriter::SERVED)

          [path, rewrite_content(path, content)]
        end

        # An asset that still has ERB after the rewrite can't be served, so it is left whole for a person.
        def rewrite_erb_asset(path, content)
          after = rewrite_content(path, content)
          return [path, content] if after.include?("<%")

          target = path.delete_suffix(".erb")
          [target, rewrite_content(target, after)]
        end

        def rewrite_content(path, content)
          extension = File.extname(path.delete_suffix(".erb"))
          asset = path.match?(ScriptRewriter::SERVED)
          return @stylesheets.rewrite(path, content) if Checker::STYLESHEET_EXTENSIONS.include?(extension) && asset
          return @scripts.rewrite(path, content) if %w[.js .mjs .jsx].include?(extension) && asset
          return @templates.rewrite(path, content) if Checker::TEMPLATE_EXTENSIONS.include?(File.extname(path)) && path.start_with?("app/", "lib/")
          return @ruby.rewrite(path, content) if ruby?(path)

          content
        end

        def ruby?(path) = (Checker::RUBY_EXTENSIONS - %w[.gemspec]).include?(File.extname(path)) || EXTENSIONLESS.include?(path)

        def ruby_changes = changes.select { |change| ruby?(change.to) }

        def unserved_links(path)
          read(path).scan(LINK_DIRECTIVE).flatten.reject { |folder| @index.served_folder?(root.join(path).dirname.join(folder).cleanpath) }
        end

        def manifest_flags
          files.select { |path| path.match?(MANIFEST) }.flat_map do |path|
            unserved_links(path).map do |folder|
              Flag.new(path, nil, "links #{folder}, which Propshaft doesn't serve; add it to config.assets.paths, then delete this file")
            end
          end
        end

        def content_flags
          final_contents.reject { |path, _| path.match?(MANIFEST) }.flat_map { |path, content| check(path, content) }
        end

        def checked_only_flags
          CHECKED_ONLY.flat_map { |entry| expand(entry) }.flat_map do |path|
            content = read(path)
            content.valid_encoding? ? check(path, content) : []
          end
        end

        def lockfile_flags
          return [] unless root.join("Gemfile.lock").file?

          @checker.check_lockfile(read("Gemfile.lock")).map { |line, message| Flag.new("Gemfile.lock", line, message) }
        end

        def check(path, content) = @checker.check(path, content).map { |line, message| Flag.new(path, line, message) }
      end
    end
  end
end
