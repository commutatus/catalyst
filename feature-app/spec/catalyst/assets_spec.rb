require "rails_helper"
require "catalyst/css_bundler"

RSpec.describe "Catalyst assets" do
  let(:assembly) { Propshaft::Assembly.new(Rails.application.config.assets) }
  let(:load_path) { assembly.load_path }

  def compiled(path) = load_path.find(path).compiled_content

  it "finds the icon fonts and country flags from the stylesheets" do
    expect(compiled("catalyst/fontawesome.css")).to match(%r{url\("/assets/catalyst/webfonts/fa-solid-900-\h+\.woff2"\)})
    %w[application ct_session].each do |stylesheet|
      Catalyst::CssBundler::PHONE_INPUT_IMAGES.each do |image|
        name, extension = image.split(".")
        expect(compiled("catalyst/#{stylesheet}.css")).to match(%r{url\("/assets/catalyst/intl-tel-input/#{name}-\h+\.#{extension}"\)})
      end
    end
  end

  it "gives scripts the digested placeholder image" do
    expect(compiled("catalyst/controllers/upload_preview_helpers.js")).to match(%r{"/assets/preview_unavailable-\h+\.svg"})
  end

  it "publishes neither npm packages nor the engine's Sass sources" do
    engine_root = Catalyst::Engine.root.to_s
    published = load_path.assets.map { |asset| asset.path.to_s }

    expect(published).to include("#{engine_root}/vendor/javascript/Sortable.min.js")
    expect(published).not_to include(a_string_starting_with("#{engine_root}/node_modules/"))
    expect(published).not_to include(a_string_starting_with("#{engine_root}/app/assets/stylesheets/"))
  end

  describe "Sprockets check" do
    let(:check) { Catalyst::Engine.instance.initializers.find { |initializer| initializer.name == "catalyst.reject_sprockets" } }

    it "stops the boot with instructions when Sprockets is loaded" do
      stub_const("Sprockets::Railtie", Class.new)

      expect { check.run(Rails.application) }.to raise_error(/Remove sprockets-rails and sassc-rails/)
    end

    it "passes without Sprockets" do
      expect { check.run(Rails.application) }.not_to raise_error
    end
  end
end
