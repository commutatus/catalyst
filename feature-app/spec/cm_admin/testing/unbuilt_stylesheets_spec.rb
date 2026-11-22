require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe CmAdmin::Testing::UnbuiltStylesheets, type: :request do
  engine_stylesheets = described_class::ENGINE_STYLESHEETS

  # Reproduces a host app that never ran cm_admin:scss:build, whatever is on disk: the engine
  # stylesheets resolve as if app/assets/builds were empty and nothing is precompiled. The built
  # files stay where they are, since parallel processes and system specs share them.
  around do |example|
    app = Rails.application
    saved = {
      assets: app.assets,
      assets_manifest: app.assets_manifest,
      precompile: app.config.assets.precompile,
      precompiled_assets: app.instance_variable_get(:@precompiled_assets),
      view_environment: ActionView::Base.assets_environment,
      view_manifest: ActionView::Base.assets_manifest
    }

    environment = Sprockets::Railtie.instance.build_environment(app)
    builds = %r{/app/assets/builds\z}
    environment.define_singleton_method(:resolve) do |path, **options|
      options[:load_paths] = config[:paths].grep_v(builds) if engine_stylesheets.include?(path)
      super(path, **options)
    end

    Dir.mktmpdir do |empty_public_assets|
      manifest = Sprockets::Manifest.new(environment, empty_public_assets)
      app.assets = ActionView::Base.assets_environment = environment
      app.assets_manifest = ActionView::Base.assets_manifest = manifest
      app.config.assets.precompile |= engine_stylesheets
      app.instance_variable_set(:@precompiled_assets, nil)
      described_class.install

      example.run
    ensure
      app.assets = saved[:assets]
      app.assets_manifest = saved[:assets_manifest]
      app.config.assets.precompile = saved[:precompile]
      app.instance_variable_set(:@precompiled_assets, saved[:precompiled_assets])
      ActionView::Base.assets_environment = saved[:view_environment]
      ActionView::Base.assets_manifest = saved[:view_manifest]
    end
  end

  it "resolves the engine stylesheets to their SCSS source, as in a host app with no build" do
    engine_stylesheets.each do |stylesheet|
      uri, = Rails.application.assets.resolve(stylesheet)

      expect(uri).to include("#{CmAdmin::Engine.root}/app/assets/stylesheets/#{stylesheet}.scss")
    end
  end

  it "takes the unbuilt stylesheets out of the precompile list" do
    expect(Rails.application.config.assets.precompile).not_to include(*engine_stylesheets)
  end

  it "renders the sign-in page with a comment in place of the stylesheet" do
    get "/users/sign_in"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<!-- cm-admin: cm_admin/cm_session is not built")
    expect(response.body).not_to match(/<link[^>]+cm_session/)
    expect(response.body).to include('<script type="importmap"')
  end

  it_behaves_like "cm_admin pages render", only: ["BlogCategory"]

  context "when the stylesheets are built" do
    around do |example|
      Rails.application.assets.singleton_class.remove_method(:resolve)
      example.run
    end

    it "links them as usual" do
      skip "needs `rails cm_admin:scss:build`" if described_class.unbuilt?(engine_stylesheets.first, Rails.application.assets)

      get "/users/sign_in"

      expect(response.body).to match(%r{<link[^>]+href="/assets/cm_admin/cm_session-\h+\.css"})
    end
  end
end
