module Catalyst
  module Testing
    # Loads the seed into an empty test database, empties it again, then runs Catalyst's checks and the app's own specs.
    class HostAppRun
      BUILT_IN_SPEC = File.expand_path("host_app_spec.rb", __dir__)
      OWN_CHECKS = /["'](?:a catalyst host app|catalyst pages render)["']/

      def initialize(root: Rails.root, output: $stdout, configurations: self.class.configurations, runner: nil)
        @root = Pathname(root)
        @output = output
        @configurations = configurations
        @runner = runner || ->(command) { system({"RAILS_ENV" => "test"}, *command, chdir: @root.to_s) }
      end

      def self.configurations
        ActiveRecord::DatabaseConfigurations.new(Rails.application.config.database_configuration)
      end

      # Returns the names of the steps that failed.
      def run
        problem = setup_problem
        return stop(problem) if problem

        results = {"Database" => prepare_database}
        if results["Database"]
          results["Seed"] = step("Loading db/seeds.rb", rails("db:seed"))
          results["Database"] = prepare_database
        end
        results["Specs"] = step(specs_title, rspec) if results["Database"]

        report(results)
      end

      private

      def setup_problem
        return "spec/rails_helper.rb is missing: run bin/rails generate rspec:install" unless @root.join("spec/rails_helper.rb").exist?

        shared = databases("test") & (@configurations.configurations.map(&:env_name).uniq - ["test"]).flat_map { |env| databases(env) }
        "The test environment uses the #{shared.first.last} database of another environment, and this command empties it" if shared.any?
      end

      def databases(env)
        @configurations.configs_for(env_name: env).map { |config| [config.host.presence || "localhost", config.database] }
      end

      def prepare_database = step("Preparing an empty test database", rails("db:create", "db:test:prepare"))

      def step(title, command)
        @output.puts "", "== #{title}"
        @output.flush
        @runner.call(command) ? true : false
      end

      def rails(*tasks) = [RbConfig.ruby, @root.join("bin/rails").to_s, *tasks]

      # The built-in spec goes first, because the Catalyst helpers only reach the specs loaded after them.
      def rspec = [RbConfig.ruby, Gem.bin_path("rspec-core", "rspec"), *(BUILT_IN_SPEC unless own_checks), "spec"]

      def specs_title
        own_checks ? "Running the app's specs, with the Catalyst checks in #{own_checks}" : "Running the Catalyst checks and the app's specs"
      end

      def own_checks
        return @own_checks if defined?(@own_checks)

        file = @root.glob("spec/**/*_spec.rb").sort.find { |path| OWN_CHECKS.match?(path.read) }
        @own_checks = file&.relative_path_from(@root)&.to_s
      end

      def stop(problem)
        @output.puts problem
        ["Setup"]
      end

      def report(results)
        @output.puts "", "== Result"
        results.each { |name, passed| @output.puts "#{passed ? "passed" : "FAILED"}  #{name}" }
        results.reject { |_name, passed| passed }.keys
      end
    end
  end
end
