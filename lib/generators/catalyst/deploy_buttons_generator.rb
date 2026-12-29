require "rails/generators"
require "open3"

module Catalyst
  module Generators
    class DeployButtonsGenerator < Rails::Generators::Base
      README = "README.md".freeze
      PUMA_CONFIG = "config/puma.rb".freeze
      START_MARKER = "<!-- catalyst:deploy-buttons -->".freeze
      END_MARKER = "<!-- /catalyst:deploy-buttons -->".freeze
      REMOTE = %r{\A(?:https://(?:[^@/]+@)?|(?:ssh://)?git@)(?<host>github\.com|gitlab\.com|bitbucket\.org)(?::\d+)?[:/](?<path>[\w.\-/]+?)(?:\.git)?/?\z}

      source_root File.expand_path("templates/deploy", __dir__)

      desc "Adds Deploy to Render and Run on Replit buttons to the README, with the files they need"

      def add_config
        template "render.yaml.tt", "render.yaml", skip: true
        template "replit.tt", ".replit", skip: true
        copy_file "deploy-database", "bin/deploy-database", skip: true
        chmod "bin/deploy-database", 0o755
      end

      def run_jobs_in_puma
        return if !queue_in_puma? || in_file?(PUMA_CONFIG, "solid_queue_mode") || !async_queue?

        append_to_file PUMA_CONFIG, <<~RUBY

          # "async" runs jobs in Puma's own process instead of four more, which a small server has no memory for.
          solid_queue_mode ENV.fetch("SOLID_QUEUE_SUPERVISOR_MODE", "fork") if ENV["SOLID_QUEUE_IN_PUMA"]
        RUBY
      end

      def add_buttons
        create_file README, "# #{app_title}\n" unless File.exist?(in_app(README))
        readme = File.read(in_app(README))

        if readme.include?(START_MARKER)
          gsub_file README, /#{Regexp.escape(START_MARKER)}.*?#{Regexp.escape(END_MARKER)}/mo, buttons
        elsif readme.include?("render.com/deploy")
          say_status :skip, "#{README} already has a deploy button", :yellow
        else
          create_file README, readme.sub(/\A(#[^\n]*\n)?\n*/) { "#{$1}#{"\n" if $1}#{deploy_section}\n" }, force: true
        end
      end

      def show_next_steps
        return if repository

        say "\n👉 After your first push, run `bin/rails generate catalyst:deploy_buttons` again to point the deploy buttons at your repository."
      end

      private

      def in_app(path) = File.expand_path(path, destination_root)

      def in_file?(path, text) = File.exist?(in_app(path)) && File.read(in_app(path)).include?(text)

      def deploy_section = ERB.new(File.read(find_in_source_paths("readme.md.tt")), trim_mode: "-").result(binding)

      def buttons
        render_url = "https://render.com/deploy"
        render_url += "?repo=#{repository[:url]}" if repository
        links = ["[![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](#{render_url})"]
        links << "[![Run on Replit](https://replit.com/badge)](https://replit.com/github.com/#{repository[:path]})" if on_github?

        [START_MARKER, links.join("\n"), *buttons_note, END_MARKER].join("\n")
      end

      def buttons_note
        return if on_github?
        return "\nReplit's button only works with GitHub, so import this repository at <https://replit.com/import>." if repository

        "\nThese buttons need your repository's address. After your first push, run " \
          "`bin/rails generate catalyst:deploy_buttons` again, then commit and push the README."
      end

      def on_github? = repository&.fetch(:host) == "github.com"

      def repository
        return @repository if defined?(@repository)

        match = REMOTE.match(git("remote", "get-url", "origin")) if git("rev-parse", "--show-prefix") == ""
        @repository = match && {host: match[:host], path: match[:path], url: "https://#{match[:host]}/#{match[:path]}"}
      end

      def git(*arguments)
        output, status = Open3.capture2("git", *arguments, chdir: destination_root, err: File::NULL)
        output.strip if status.success?
      rescue Errno::ENOENT
        nil
      end

      def app_title = File.basename(destination_root).titleize

      def service_name = File.basename(destination_root).parameterize(separator: "-").tr("_", "-")

      # Rails reads CACHE_DATABASE_URL for the cache database, and so on.
      def database_variables
        ["DATABASE_URL"] + extra_databases.map { |name| "#{name.upcase}_DATABASE_URL" }
      end

      def extra_databases
        ActiveRecord::Base.configurations.configs_for(env_name: "production").map(&:name).drop(1)
      end

      def health_check? = in_file?("config/routes.rb", "rails/health#show")

      def first_user? = in_file?("db/seeds.rb", "FIRST_USER_EMAIL")

      def queue_in_puma? = in_file?(PUMA_CONFIG, "SOLID_QUEUE_IN_PUMA")

      def async_queue? = Gem::Requirement.new(">= 1.3").satisfied_by?(Gem.loaded_specs["solid_queue"]&.version || Gem::Version.new("0"))
    end
  end
end
