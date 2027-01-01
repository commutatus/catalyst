require "fileutils"
require "open3"
require "tempfile"

module Catalyst
  module Upgrade
    class Runner
      Change = Struct.new(:from, :to, :before, :after) do
        def moved? = from != to

        def edited? = before != after

        def changed_lines
          old_lines, new_lines = [before, after].map { |content| content.to_s.lines.tally }
          [[old_lines, new_lines], [new_lines, old_lines]].map do |lines, others|
            lines.sum { |line, count| [count - others.fetch(line, 0), 0].max }
          end.max
        end
      end

      Flag = Struct.new(:path, :line, :message)

      SCANNED = %w[app config lib spec test db/seeds.rb db/seeds].freeze
      SKIPPED = %r{\A(?:app/assets/builds|config/credentials|config/master\.key)(?:/|\z)}
      CHECKED_ONLY = %w[Gemfile Rakefile Procfile Procfile.dev Dockerfile bin/ci bin/setup bin/dev .github/workflows].freeze
      TEXT_EXTENSIONS = (Rewriter::RUBY_EXTENSIONS + Rewriter::TEMPLATE_EXTENSIONS + Rewriter::ASSET_EXTENSIONS +
        Rewriter::LOCALE_EXTENSIONS).freeze

      attr_reader :root

      def initialize(root:)
        @root = Pathname(root)
      end

      def changes
        @changes ||= (files - deletions).filter_map do |path|
          target = move_target(path)
          next if target.nil?

          before = read(path) if text?(path)
          before = nil unless before&.valid_encoding?
          after = before && rewriter.rewrite(target, before, admin_concern: admin_concern?(path))
          after = add_table_name(target, after) if after
          change = Change.new(from: path, to: target, before:, after:)
          change if change.moved? || change.edited?
        end
      end

      def deletions
        @deletions ||= files & Names::AUTHENTICATABLE_FILES
      end

      def flags
        @flags ||= conflict_flags + header_flags + syntax_flags + ambiguity_flags + association_flags + table_name_flags + leftover_flags +
          checked_only_flags
      end

      def apply!
        conflicts = conflict_flags.map(&:path)
        deletions.each { |path| root.join(path).delete }
        changes.each do |change|
          next if conflicts.include?(change.from)

          destination = root.join(change.to)
          FileUtils.mkdir_p(destination.dirname)
          if change.before
            destination.write(change.after)
            root.join(change.from).delete if change.moved?
          else
            FileUtils.mv(root.join(change.from), destination)
          end
        end
        remove_empty_directories
      end

      def report(io = $stdout, diff: false, applied: false)
        moved = changes.select(&:moved?)
        edited = changes.select(&:edited?)
        io.puts(applied ? title : "#{title} (dry run: nothing is written)")
        io.puts
        io.puts "Move #{moved.size} file(s):"
        moved.each { |change| io.puts "  #{change.from} -> #{change.to}" }
        io.puts
        io.puts "Edit #{edited.size} file(s):"
        edited.each { |change| io.puts "  #{change.to} (#{change.changed_lines} line(s))" }
        io.puts
        io.puts "Remove #{deletions.size} file(s):"
        deletions.each { |path| io.puts "  #{path}" }
        if flags.any?
          io.puts
          io.puts "Change by hand:"
          flags.each { |flag| io.puts "  #{[flag.path, flag.line].compact.join(":")} #{flag.message}" }
        end
        edited.each { |change| io.puts unified_diff(change) } if diff
        io.puts
        io.puts(applied ? "Done. Review the changes with git diff." : "Run again with APPLY=1 to make these changes, or DIFF=1 to see them.")
      end

      private

      def title = "Catalyst upgrade"

      def scanned = SCANNED

      def skipped = SKIPPED

      def moved_directories = Names::DIRECTORIES.map(&:first)

      def rewriter
        @rewriter ||= Rewriter.new(host_concerns:)
      end

      def files
        @files ||= scanned.flat_map { |entry| expand(entry) }.reject { |path| path.match?(skipped) }.sort
      end

      def expand(entry)
        full = root.join(entry)
        return [entry] if full.file?
        return [] unless full.directory?

        Dir.glob("**/*", File::FNM_DOTMATCH, base: full).filter_map do |relative|
          path = "#{entry}/#{relative}"
          path if root.join(path).file?
        end
      end

      def move_target(path)
        Names::FILES.each { |from, to| return to if path == from }
        Names.model_file_moves.each { |from, to| return to if path == from }
        Names::DIRECTORIES.each { |from, to| return path.sub(from, to) if path.start_with?("#{from}/") }
        path
      end

      # A host override replaces the engine's model file, so it needs the engine's explicit table name:
      # inside the Catalyst namespace Rails would otherwise look for catalyst_roles.
      def add_table_name(target, content)
        old_name, new_name = Names::MODELS.find { |_old, new| target == "app/models/#{new.underscore}.rb" }
        return content if old_name.nil? || new_name == "Catalyst::Current" || content.include?("self.table_name")

        table_name = Names::TABLES.fetch(old_name.tableize, old_name.tableize)
        content.sub(/^class #{Regexp.escape(new_name)} < .*\n/) { |line| "#{line}  self.table_name = \"#{table_name}\"\n\n" }
      end

      def text?(path) = TEXT_EXTENSIONS.include?(File.extname(path))

      def read(path) = root.join(path).read(encoding: "UTF-8")

      def admin_concern?(path) = path.start_with?("#{Names::ADMIN_CONCERNS_DIRECTORY.first}/") && path.end_with?(".rb")

      # app/models/concerns/cm_admin/billing/invoice.rb => CmAdmin::Billing::Invoice and CmAdmin::Billing
      def host_concerns
        files.select { |path| admin_concern?(path) }.flat_map do |path|
          segments = path.delete_prefix("#{Names::ADMIN_CONCERNS_DIRECTORY.first}/").delete_suffix(".rb").split("/").map(&:camelize)
          segments.each_index.map { |index| (["CmAdmin"] + segments[0..index]).join("::") }
        end.uniq
      end

      def conflict_flags
        @conflict_flags ||= begin
          sources = changes.map(&:from)
          changes.select(&:moved?).filter_map do |change|
            next unless root.join(change.to).exist? && !sources.include?(change.to)

            Flag.new(change.from, nil, "is not moved: #{change.to} already exists")
          end
        end
      end

      def header_flags
        changes.select { |change| admin_concern?(change.from) && !change.after.to_s.match?(/\b(module|class) (Catalyst::)?Admin::/) }
          .map { |change| Flag.new(change.to, 1, "could not rewrite the module header; it should define Catalyst::Admin::...") }
      end

      def syntax_flags
        ruby_changes.select { |change| Prism.parse_success?(change.before) && !Prism.parse_success?(change.after) }
          .map { |change| Flag.new(change.to, nil, "no longer parses after the rewrite; fix it by hand") }
      end

      def association_flags
        final_contents.select { |path, _| Rewriter::RUBY_EXTENSIONS.include?(File.extname(path)) }.flat_map do |path, content|
          rewriter.multiline_associations(content).map do |line, name, target|
            Flag.new(path, line, "association :#{name} continues on the next line; add class_name: \"#{target}\"")
          end
        end
      end

      # [path after the upgrade, content after the upgrade] for every text file.
      def final_contents
        @final_contents ||= begin
          by_source = changes.index_by(&:from)
          files.select { |path| text?(path) && !deletions.include?(path) }.filter_map do |path|
            change = by_source[path]
            content = change ? change.after : read(path)
            [change ? change.to : path, content] if content&.valid_encoding?
          end
        end
      end

      def table_name_flags
        final_contents.select { |path, _| Rewriter::RUBY_EXTENSIONS.include?(File.extname(path)) }.flat_map do |path, content|
          rewriter.bare_table_names(content).map do |line, table|
            Flag.new(path, line, "\"#{table}\" may name the table, which is now #{Names::TABLES.fetch(table)}")
          end
        end
      end

      def ambiguity_flags
        ruby_changes.flat_map do |change|
          rewriter.ambiguous_plain_constants(change.before).map do |name|
            Flag.new(change.to, nil, "defines #{name} inside another module, so its bare #{name} references were left alone")
          end
        end
      end

      def ruby_changes
        changes.select { |change| change.before && Rewriter::RUBY_EXTENSIONS.include?(File.extname(change.to)) }
      end

      def leftover_flags
        final_contents.flat_map do |path, content|
          matches(path, content, /(?<![\w:])CmAdmin(?!\w)/, "still references CmAdmin") +
            matches(path, content, /\bcm_admin:[a-z_]+/, "runs a cm_admin: rake task; rename it to catalyst:") +
            auth_copy_matches(path, content)
        end
      end

      def checked_only_flags
        CHECKED_ONLY.flat_map { |entry| expand(entry) }.select { |path| root.join(path).file? }.flat_map do |path|
          content = read(path)
          matches(path, content, /\bcm_admin:[a-z_]+/, "runs a cm_admin: rake task; rename it to catalyst:") +
            matches(path, content, /\bgem\s+["']cm[-_]admin["']/, "still installs cm-admin; switch to gem \"catalyst\" in a source block") +
            auth_copy_matches(path, content)
        rescue ArgumentError
          []
        end
      end

      def auth_copy_matches(path, content)
        matches(path, content, %r{devise/(models|strategies)/(cm_admin|catalyst)_authenticatable},
          "references the host copy of the gem's Devise strategy or model; remove it — the gem registers them itself") +
          matches(path, content, /(?<![\w\/])(cm_admin_authenticatable|CmAdminAuthenticatable)(?!\w)/,
            "still references cm_admin_authenticatable; the gem registers the auth strategy itself")
      end

      def matches(path, content, pattern, message)
        content.each_line.with_index(1).filter_map { |line, number| Flag.new(path, number, message) if line.match?(pattern) }
      end

      def unified_diff(change)
        Tempfile.create("before") do |before|
          Tempfile.create("after") do |after|
            before.write(change.before)
            after.write(change.after)
            [before, after].each(&:flush)
            output, = Open3.capture2("diff", "-u", "--label", change.from, "--label", change.to, before.path, after.path)
            output
          end
        end
      end

      def remove_empty_directories
        moved_directories.map { |directory| root.join(directory) }.select(&:directory?).each do |directory|
          Dir.glob("**/", base: directory).sort_by { |relative| -relative.count("/") }.each do |relative|
            path = directory.join(relative)
            path.rmdir if path.directory? && path.empty?
          end
          directory.rmdir if directory.empty?
        end
        deletions.flat_map { |path| root.join(path).dirname.ascend.first(2) }.uniq
          .sort_by { |directory| -directory.to_s.length }.each do |directory|
            directory.rmdir if directory.directory? && directory.empty?
          end
      end
    end
  end
end
