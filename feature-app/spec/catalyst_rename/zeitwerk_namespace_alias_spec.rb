require "rails_helper"
require "tmpdir"

# Phase 0 spike for the Catalyst rename (see spec/catalyst_rename/README.md).
#
# After the rename the gem's real namespace is `Catalyst`, defined in lib/ (not reloadable), and
# `CmAdmin = Catalyst` is kept as an alias. The engine's app/ directories are renamed to `catalyst/`,
# but host apps still have `app/policies/cm_admin/`, `app/models/concerns/cm_admin/` and
# `app/controllers/cm_admin/application_controller.rb`. This spec checks that Zeitwerk loads, reloads
# and eager loads both directory names into the one module, and that a host file still shadows the
# engine file of the same name, as `CmAdmin::ApplicationController` does today.
#
# The spike uses throwaway constant names and its own loader so it cannot affect the real engine.
RSpec.describe "Catalyst rename: Zeitwerk with an aliased namespace" do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    ensure
      @loader&.unload
      @loader&.unregister
      Object.send(:remove_const, :CmAdminSpike) if Object.const_defined?(:CmAdminSpike, false)
      Object.send(:remove_const, :CatalystSpike) if Object.const_defined?(:CatalystSpike, false)
    end
  end

  def write(relative_path, source)
    path = File.join(@dir, relative_path)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, source)
  end

  # Mirrors Rails: the host app's directories come before the engine's in the autoload paths.
  def build_loader
    Object.const_set(:CatalystSpike, Module.new)
    Object.const_set(:CmAdminSpike, CatalystSpike)

    @loader = Zeitwerk::Loader.new
    @loader.push_dir(File.join(@dir, "host"))
    @loader.push_dir(File.join(@dir, "engine"))
    @loader.enable_reloading
    @loader.setup
  end

  before do
    # Engine code, after the rename.
    write("engine/catalyst_spike/resource_controller.rb", <<~RUBY)
      module CatalystSpike
        class ResourceController
          def self.origin = :engine
        end
      end
    RUBY
    write("engine/catalyst_spike/application_controller.rb", <<~RUBY)
      module CatalystSpike
        class ApplicationController
          def self.origin = :engine
        end
      end
    RUBY

    # Host code, untouched: still written against CmAdmin and stored under cm_admin/.
    write("host/cm_admin_spike/user_policy.rb", <<~RUBY)
      module CmAdminSpike
        class UserPolicy
          def self.origin = :host
        end
      end
    RUBY
    write("host/cm_admin_spike/blog_post.rb", <<~RUBY)
      module CmAdminSpike
        module BlogPost
          def self.origin = :host
        end
      end
    RUBY
    write("host/cm_admin_spike/application_controller.rb", <<~RUBY)
      module CmAdminSpike
        class ApplicationController
          def self.origin = :host
        end
      end
    RUBY
  end

  it "autoloads host files under cm_admin/ and engine files under catalyst/ into the same module" do
    build_loader

    expect(CmAdminSpike::UserPolicy.origin).to eq(:host)
    expect(CatalystSpike::UserPolicy).to equal(CmAdminSpike::UserPolicy)
    expect(CmAdminSpike::BlogPost.origin).to eq(:host)
    expect(CmAdminSpike::ResourceController.origin).to eq(:engine)
    expect("CmAdminSpike::UserPolicy".constantize).to equal(CatalystSpike::UserPolicy)
  end

  it "keeps the host's ApplicationController ahead of the engine's" do
    build_loader

    expect(CatalystSpike::ApplicationController.origin).to eq(:host)
    expect(@loader.all_expected_cpaths.values.count("CatalystSpike::ApplicationController")).to eq(1)
  end

  # Why namespaced engine models (Catalyst::Role) clash with the host concern convention: a host
  # model `Role` gets its admin concern at app/models/concerns/cm_admin/role.rb, which is the same
  # constant as an engine model at catalyst/role.rb. The host file wins and the engine model is gone.
  it "lets a host concern replace a namespaced engine model of the same name" do
    write("engine/catalyst_spike/role.rb", <<~RUBY)
      module CatalystSpike
        class Role
          def self.origin = :engine_model
        end
      end
    RUBY
    write("host/cm_admin_spike/role.rb", <<~RUBY)
      module CmAdminSpike
        module Role
          def self.origin = :host_concern
        end
      end
    RUBY
    build_loader

    expect(CatalystSpike::Role).to be_instance_of(Module)
    expect(CatalystSpike::Role.origin).to eq(:host_concern)
  end

  it "reports constant paths under the real name, which the on_load hooks receive" do
    seen = []
    build_loader
    @loader.on_load { |cpath, _value, _abspath| seen << cpath }

    CmAdminSpike.const_get(:UserPolicy)
    CatalystSpike.const_get(:ResourceController)

    expect(seen).to contain_exactly("CatalystSpike::UserPolicy", "CatalystSpike::ResourceController")
  end

  it "reloads constants from both directory names" do
    build_loader
    first = CmAdminSpike::UserPolicy
    CatalystSpike.const_get(:ResourceController)

    write("host/cm_admin_spike/user_policy.rb", <<~RUBY)
      module CmAdminSpike
        class UserPolicy
          def self.origin = :host_reloaded
        end
      end
    RUBY
    @loader.reload

    # Unloaded and set to autoload again, rather than still holding the old class.
    expect(CmAdminSpike.autoload?(:ResourceController)).to be_truthy
    expect(CmAdminSpike::UserPolicy.origin).to eq(:host_reloaded)
    expect(CmAdminSpike::UserPolicy).not_to equal(first)
    expect(CatalystSpike::ResourceController.origin).to eq(:engine)
  end

  it "eager loads both directory names" do
    build_loader
    @loader.eager_load

    expect(CatalystSpike.constants(false)).to include(:UserPolicy, :BlogPost, :ApplicationController, :ResourceController)
  end
end
