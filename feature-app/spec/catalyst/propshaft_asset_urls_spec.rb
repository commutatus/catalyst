require "rails_helper"

# Loading all of propshaft would replace the Sprockets settings this app runs on.
module Propshaft
  mattr_accessor :logger, default: Logger.new(IO::NULL)
end
require "propshaft/assembly"
require "catalyst/propshaft_asset_urls"

RSpec.describe "Catalyst stylesheets under Propshaft" do
  let(:root) { Pathname.new(Dir.mktmpdir) }
  let(:compilers) { [["text/css", Catalyst::PropshaftAssetUrls], ["text/css", Propshaft::Compiler::CssAssetUrls]] }
  let(:assembly) do
    Propshaft::Assembly.new(ActiveSupport::OrderedOptions.new.merge!(
      paths: [root], version: "1", prefix: "/assets", compilers:, output_path: root.join("public")
    ))
  end

  after { FileUtils.rm_rf(root) }

  def write(path, content = "")
    root.join(path).tap { |file| file.dirname.mkpath }.write(content)
  end

  def compile(path) = assembly.compilers.compile(assembly.load_path.find(path))

  it "finds the icon fonts and country flags from the asset root" do
    write "catalyst/webfonts/fa-solid-900.woff2"
    write "intl-tel-input/build/img/flags.webp"
    write "catalyst/fontawesome.css", 'a { src: url("catalyst/webfonts/fa-solid-900.woff2") }'
    write "catalyst/application.css", "a { --flags: url(intl-tel-input/build/img/flags.webp) }"

    expect(compile("catalyst/fontawesome.css")).to match(%r{url\("/assets/catalyst/webfonts/fa-solid-900-\h+\.woff2"\)})
    expect(compile("catalyst/application.css")).to match(%r{url\("/assets/intl-tel-input/build/img/flags-\h+\.webp"\)})
  end

  it "leaves other URLs and the host app's stylesheets alone" do
    write "catalyst/logo.svg"
    write "catalyst/custom.css", "a { background: url(logo.svg) }"
    write "admin/intl-tel-input/flags.webp"
    write "admin/site.css", "a { background: url(intl-tel-input/flags.webp) }"

    expect(compile("catalyst/custom.css")).to match(%r{/assets/catalyst/logo-\h+\.svg})
    expect(compile("admin/site.css")).to match(%r{/assets/admin/intl-tel-input/flags-\h+\.webp})
  end
end
