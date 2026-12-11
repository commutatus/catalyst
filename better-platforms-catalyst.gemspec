require_relative "lib/catalyst/version"

Gem::Specification.new do |spec|
  spec.name = "better-platforms-catalyst"
  spec.version = Catalyst::VERSION
  spec.authors = %w[Michael Anbazhagan Barath Pranav Mahaveer Austin Kishore Venkatesh Brijesh]
  spec.email = ["mkv@commutatus.com", "anbu@commutatus.com", "barath@commutatus.com", "pranav@commutatus.com",
    "mahaveer@commutatus.com", "austin@commutatus.com", "kishore@commutatus.com",
    "pothem@commutatus.com", "brijesh@commutatus.com"]

  spec.summary = "Catalyst is a robust gem designed to assist in creating admin panels for Rails applications"
  spec.description = "Catalyst provides a streamlined and efficient solution for building customized admin panels within the context of Rails applications. " \
                     "Its robust features empower developers to effortlessly generate and manage administrative interfaces with precision and ease."
  spec.homepage = "https://github.com/commutatus/catalyst"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata = {
    # Another gem named catalyst is on rubygems.org, so this one must never be pushed there.
    "allowed_push_host" => "https://gems.betterplatforms.dev",
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "https://github.com/commutatus/catalyst",
    "github_repo" => "ssh://github.com/commutatus/catalyst",
    "rubygems_mfa_required" => "true",
    "default_lint_roller_plugin" => "RuboCop::Cop::Catalyst::Plugin"
  }
  # spec.metadata["changelog_uri"] = "TODO: Put your gem's CHANGELOG.md URL here."

  # Only ship what the engine needs at runtime. package.json and package-lock.json are
  # used by Catalyst::CssBundler (npm install in the gem root) and deploy-config by ConfigDeploySync.
  # The Markdown docs are shipped so coding agents can read version-matched docs locally.
  # Docker builds (e.g. PR review apps) copy the source without .git, so fall back to a glob there.
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    tracked_files = if File.exist?(".git")
      `git ls-files -z`.split("\x0")
    else
      Dir.glob("**/*").select { |f| File.file?(f) }
    end
    tracked_files.select do |f|
      f.match?(%r{\A(app|config|deploy-config|lib|mobile-template|vendor)/}) ||
        f.match?(%r{\Adocs-site/docs/.*\.md\z}) ||
        f.match?(%r{\Aonboardings/.*\.yml\z}) ||
        %w[package.json package-lock.json README.md LICENSE.txt CHANGELOG.md].include?(f)
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]
  spec.add_dependency "ar_lazy_preload", ">= 2.1"
  spec.add_dependency "blueprinter"
  spec.add_dependency "caxlsx_rails"
  spec.add_dependency "cocoon", "~> 1.2.15"
  spec.add_dependency "commonmarker", ">= 2.10"
  spec.add_dependency "csv", ">= 3.3.0"
  spec.add_dependency "csv-importer", ">= 0.8.2"
  spec.add_dependency "devise", ">= 4.9"
  spec.add_dependency "dry-swagger"
  spec.add_dependency "dry-validation"
  spec.add_dependency "groupdate", ">= 5.1.0"
  spec.add_dependency "i18n-active_record", "~> 1.4.0"
  spec.add_dependency "importmap-rails"
  spec.add_dependency "jwt", "~> 2.7"
  spec.add_dependency "lexxy", "~> 1.0"
  spec.add_dependency "lint_roller", "~> 1.1"
  spec.add_dependency "local_time", "~> 3.0.2"
  spec.add_dependency "mcp", ">= 0.23.0"
  spec.add_dependency "money-rails", ">= 3.0.0"
  spec.add_dependency "ostruct", ">= 0.6.0"
  spec.add_dependency "pagy", "~> 4.11.0"
  spec.add_dependency "pundit", "~> 2.5.0"
  spec.add_dependency "rails", ">= 8.0.2"
  spec.add_dependency "roo", ">= 2.10.0"
  spec.add_dependency "rswag-ui", "~> 2.17.0"
  spec.add_dependency "ruby_llm", ">= 2.2.3"
  spec.add_dependency "sidekiq", ">= 7.0.0"
  spec.add_dependency "sidekiq-cron", ">= 1.8.0"
  spec.add_dependency "slim", ">= 4.1.0"
  spec.add_dependency "view_component", "~> 4.0"
end
