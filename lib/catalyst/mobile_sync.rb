# frozen_string_literal: true

require "digest"
require "erb"
require "fileutils"
require "find"
require "json"
require "yaml"

module Catalyst
  # Generates a host app's iOS and Android shells (Hotwire Native) from the templates bundled with
  # the gem (`mobile-template/`) and the app's `config/catalyst_mobile.yml`.
  #
  # Like ConfigDeploySync, a marker file records SHA256 checksums so drift is detected without a
  # manual version bump: one of everything the output is made from (templates, settings, logo,
  # overrides) and one of the generated files, so hand edits are caught too.
  module MobileSync
    class Error < StandardError; end

    class SettingsError < Error; end

    class LogoError < Error; end

    TEMPLATE_DIR = File.expand_path("../../mobile-template", __dir__)
    SETTINGS_FILE = "config/catalyst_mobile.yml"
    MARKER_FILE = ".catalyst-mobile"
    OVERRIDES_DIR = "overrides"
    LOGO_SIZE = 1024
    SYNC_COMMAND = "rails catalyst:mobile:sync"

    class << self
      def generator
        # Rails loads routes lazily, and the engine's mount path is unknown until they are loaded.
        Rails.application.try(:reload_routes_unless_loaded)
        Generator.new(
          app_dir: Rails.root.to_s,
          default_mount_path: Catalyst::Engine.mount_path,
          default_app_name: Rails.application.class.module_parent_name.titleize,
          tab_icons: sidebar_icons
        )
      end

      # Every icon the sidebar can show, so each user's tabs find their images whatever they may open.
      # Models register when they load, so the app is eager loaded to see all of them, as in production.
      def sidebar_icons
        Rails.application.eager_load!
        sidebar_items = ->(items) { items.to_a.flat_map { |item| [item[:icon_name], *sidebar_items.call(item[:children])] } }
        (sidebar_items.call(Catalyst.config.sidebar) + Catalyst.config.catalyst_models.map(&:icon_name) + ["fa fa-th-large"]).compact_blank.uniq
      end

      # Hosts that don't build mobile apps have no settings file and are never warned.
      def check_mobile_sync!
        return unless Rails.env.development? && Rails.root.join(SETTINGS_FILE).exist?
        return if generator.synced?

        puts "\n\e[33m⚠️  Mobile apps are out of date\e[0m"
        puts "  Run `#{SYNC_COMMAND}` and commit the changes.\n\n"
        puts "-" * 80
      end
    end

    class Generator
      # Template files that become output, relative to the template directory. Everything else in
      # it (the starter settings file, the default logo) is input only.
      OUTPUT_ROOTS = %w[ios android fastlane Gemfile .gitignore README.md.erb].freeze
      APP_OUTPUT_ROOTS = %w[.github].freeze
      BRANDING = {
        ios_icon: "ios/Catalyst/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
        ios_launch_logo: "ios/Catalyst/Assets.xcassets/LaunchLogo.imageset/LaunchLogo.png",
        android_logo: "android/app/src/main/res/drawable-nodpi/catalyst_logo.png"
      }.freeze

      attr_reader :app_dir, :template_dir

      def initialize(app_dir:, template_dir: TEMPLATE_DIR, default_mount_path: nil, default_app_name: "My App", tab_icons: [], font_awesome_dir: TabIcons::DIR)
        @app_dir = app_dir.to_s
        @template_dir = template_dir.to_s
        @default_mount_path = default_mount_path
        @default_app_name = default_app_name
        @tab_icons = TabIcons.new(tab_icons, dir: font_awesome_dir)
      end

      def settings_path
        File.join(app_dir, SETTINGS_FILE)
      end

      def configured?
        File.exist?(settings_path)
      end

      def settings
        @settings ||= Settings.load(settings_path, default_mount_path: @default_mount_path)
      end

      def output_dir
        File.expand_path(settings.output_dir, app_dir)
      end

      def marker_path
        File.join(output_dir, MARKER_FILE)
      end

      # Returns true when it wrote the starter settings file.
      def create_settings
        return false if configured?

        FileUtils.mkdir_p(File.dirname(settings_path))
        File.write(settings_path, render_erb(File.join(template_dir, SETTINGS_FILE + ".erb"), StarterSettings.new(@default_app_name)))
        true
      end

      def sync!
        files = render
        app_files = render_app_files
        (marker.fetch("files", []) - files.keys).each { |path| FileUtils.rm_f(File.join(output_dir, path)) }
        (marker.fetch("app_files", []) - app_files.keys).each { |path| FileUtils.rm_f(File.join(app_dir, path)) }
        write_files(files, output_dir)
        write_files(app_files, app_dir)
        write_marker(files.keys, app_files.keys)
        true
      end

      def synced?
        configured? && marker["source"] == source_checksum &&
          marker["output"] == output_checksum(marker.fetch("files", []), marker.fetch("app_files", []))
      rescue Error, SystemCallError
        false
      end

      def logo_path
        settings.logo ? File.expand_path(settings.logo, app_dir) : File.join(template_dir, "config/logo.png")
      end

      private

      # { "ios/project.yml" => [content, file mode] } for every file the shells are made of.
      def render
        render_templates(template_files.reject { |path, _| app_output_path?(path) }).merge(branding_files, @tab_icons.files)
      end

      def render_app_files
        return {} unless settings.github_actions

        render_templates(template_files.select { |path, _| app_output_path?(path) })
      end

      def render_templates(templates)
        context = TemplateContext.new(settings, rails_root_from_platform_dir)
        templates.to_h do |path, source|
          content = path.end_with?(".erb") ? render_erb(source, context) : File.binread(source)
          [path.delete_suffix(".erb"), [content, File.stat(source).mode & 0o777]]
        end
      end

      def app_output_path?(path)
        path.delete_suffix(".erb").start_with?(".github/")
      end

      # Relative path => source file, with the host app's overrides replacing the gem's templates.
      def template_files
        bundled = (OUTPUT_ROOTS + APP_OUTPUT_ROOTS).flat_map { |root| files_under(File.join(template_dir, root), template_dir) }
        overrides = files_under(overrides_dir, overrides_dir)
        without_overridden = bundled.reject { |path, _| overrides.any? { |other, _| other.delete_suffix(".erb") == path.delete_suffix(".erb") } }
        (without_overridden + overrides).sort.to_h
      end

      def files_under(path, base)
        return [] unless File.exist?(path)

        Find.find(path).select { |file| File.file?(file) }.map { |file| [file.delete_prefix("#{base}/"), file] }
      end

      def overrides_dir
        File.join(output_dir, OVERRIDES_DIR)
      end

      def branding_files
        logo = read_logo
        data = File.binread(logo_path)
        {
          BRANDING[:ios_icon] => [logo.flatten(settings.background_rgb), 0o644],
          BRANDING[:ios_launch_logo] => [data, 0o644],
          BRANDING[:android_logo] => [data, 0o644]
        }
      end

      def read_logo
        raise LogoError, "#{logo_path} does not exist. Set `logo` in #{SETTINGS_FILE} to a #{LOGO_SIZE}x#{LOGO_SIZE} PNG, or remove it to use the default." unless File.file?(logo_path)

        logo = Png.new(File.binread(logo_path))
        unless logo.width == LOGO_SIZE && logo.height == LOGO_SIZE
          raise LogoError, "#{logo_path} is #{logo.width}x#{logo.height}. The logo must be a square #{LOGO_SIZE}x#{LOGO_SIZE} PNG."
        end
        logo
      rescue LogoError => e
        raise e if e.message.start_with?(logo_path)

        raise LogoError, "#{logo_path} #{e.message}"
      end

      def render_erb(source, context)
        ERB.new(File.read(source), trim_mode: "-").result(context.template_binding)
      end

      def rails_root_from_platform_dir
        Pathname.new(app_dir).relative_path_from(Pathname.new(File.join(output_dir, "ios"))).to_s
      end

      def write_files(files, base_dir)
        files.each do |path, (content, mode)|
          target = File.join(base_dir, path)
          FileUtils.mkdir_p(File.dirname(target))
          File.binwrite(target, content)
          File.chmod(mode, target)
        end
      end

      def marker
        @marker ||= (File.exist?(marker_path) && YAML.safe_load_file(marker_path)) || {}
      rescue Psych::Exception
        {}
      end

      def write_marker(paths, app_paths)
        @marker = {
          "source" => source_checksum,
          "output" => output_checksum(paths, app_paths),
          "files" => paths.sort,
          "app_files" => app_paths.sort
        }
        header = "# Written by `#{SYNC_COMMAND}`. Do not edit: it records what the files in this folder were generated from.\n"
        File.write(marker_path, header + @marker.to_yaml.delete_prefix("---\n"))
      end

      # Everything the output depends on: the gem's templates, the settings (with defaults filled
      # in, so a new engine mount path counts), the logo, the host app's overrides and the sidebar's icons.
      def source_checksum
        digest = Digest::SHA256.new
        add_directory(digest, template_dir)
        add_directory(digest, overrides_dir)
        digest.update(settings.to_h.to_json)
        digest.update(rails_root_from_platform_dir)
        digest.file(logo_path) if File.file?(logo_path)
        digest.update(@tab_icons.icons.map(&:image_name).to_json)
        digest.update(TabIcons.version.to_s)
        digest.hexdigest
      end

      def output_checksum(paths, app_paths = [])
        digest = Digest::SHA256.new
        paths.sort.each do |path|
          digest.update(path)
          file = File.join(output_dir, path)
          File.file?(file) ? digest.file(file) : digest.update("missing")
        end
        app_paths.sort.each do |path|
          digest.update(path)
          file = File.join(app_dir, path)
          File.file?(file) ? digest.file(file) : digest.update("missing")
        end
        digest.hexdigest
      end

      def add_directory(digest, dir)
        files_under(dir, dir).sort.each do |path, file|
          digest.update(path)
          digest.file(file)
        end
      end
    end

    # What templates can use: the settings, plus escaping for the file formats that need it.
    class TemplateContext
      attr_reader :settings, :rails_root

      def initialize(settings, rails_root)
        @settings = settings
        @rails_root = rails_root
      end

      def template_binding
        binding
      end

      def ruby_string(value)
        value.to_s.inspect
      end

      def json_string(value)
        value.to_s.to_json
      end

      # `//` starts a comment in an xcconfig file, so `http://host` is written `http:/$()/host`.
      def xcconfig(value)
        value.to_s.gsub("//", "/$()/")
      end

      # Java reads .properties files as ISO-8859-1 and treats backslashes as escapes.
      def properties(value)
        value.to_s.gsub("\\", "\\\\\\\\").gsub(/[^\x20-\x7E]/) { |char| char.encode("UTF-16BE").unpack("n*").map { |unit| format("\\u%04X", unit) }.join }
      end

      def hex_components
        %w[red green blue].zip(settings.background_rgb).to_h { |name, value| [name, format("0x%02X", value)] }
      end
    end

    StarterSettings = Struct.new(:app_name) do
      def template_binding
        binding
      end

      def app_id
        "com.example.#{app_name.downcase.gsub(/[^a-z0-9]/, "")}"
      end
    end
  end
end

require "catalyst/mobile_sync/settings"
require "catalyst/mobile_sync/png"
require "catalyst/mobile_sync/tab_icons"
