require_relative 'lib/cm_admin/version'

Gem::Specification.new do |spec|
  spec.name          = 'cm-admin'
  spec.version       = CmAdmin::VERSION
  spec.authors       = %w[Michael Anbazhagan Ayza Barath Pranav Mahaveer Austin]
  spec.email         = ['mkv@commutatus.com', 'anbublacky@gmail.com', 'ayza@commutatus.com', 'barath@commutatus.com', 'pranav@commutatus.com', 'mahaveer@commutatus.com', 'austin@commutatus.com']

  spec.summary       = 'DEPRECATED: cm-admin is now Catalyst. Use the better-platforms-catalyst gem instead.'
  spec.description   = 'cm-admin has been renamed to Catalyst and is now published as better-platforms-catalyst ' \
                       '(https://rubygems.org/gems/better-platforms-catalyst). This is the final release of cm-admin: ' \
                       'it works the same as 4.6.5 and will get no further updates. Catalyst is not a drop-in ' \
                       'replacement, so follow the upgrade guides before you switch an existing app: ' \
                       'https://docs.catalyst.betterplatforms.net/docs/upgrading'
  spec.homepage      = 'https://github.com/commutatus/catalyst'
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 3.3.0'

  # spec.metadata["allowed_push_host"] = "TODO: Set to 'http://mygemserver.com'"

  spec.metadata = {
    'allowed_push_host' => 'https://rubygems.org',
    'homepage_uri' => spec.homepage,
    'source_code_uri' => 'https://github.com/commutatus/catalyst',
    'documentation_uri' => 'https://docs.catalyst.betterplatforms.net/docs/upgrading'
  }

  spec.post_install_message = <<~MESSAGE
    cm-admin has been renamed to Catalyst. The new gem is better-platforms-catalyst:
    https://rubygems.org/gems/better-platforms-catalyst

    This is the final release of cm-admin. It works the same as 4.6.5 and will get no
    further updates.

    Catalyst is not a drop-in replacement: it needs Rails 8 and has breaking changes.
    Follow the upgrade guides before you switch an existing app:
    https://docs.catalyst.betterplatforms.net/docs/upgrading
  MESSAGE
  # spec.metadata["changelog_uri"] = "TODO: Put your gem's CHANGELOG.md URL here."

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    `git ls-files -z`.split("\x0").reject { |f| f.match(%r{^(test|spec|features|feature-app)/}) }
  end
  spec.bindir        = 'exe'
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']
  spec.add_runtime_dependency 'caxlsx_rails'
  spec.add_runtime_dependency 'cocoon', '~> 1.2.15'
  spec.add_runtime_dependency 'csv-importer', '>= 0.8.2'
  spec.add_runtime_dependency 'local_time', '~> 3.0.2'
  spec.add_runtime_dependency 'pagy', '~> 4.11.0'
  spec.add_runtime_dependency 'pundit', '~> 2.2.0'
  spec.add_runtime_dependency 'rails', '>= 7.0'
  spec.add_runtime_dependency 'slim', '>= 4.1.0'
  spec.add_runtime_dependency 'csv', '>= 3.3.0'
  spec.add_dependency 'importmap-rails'
end
