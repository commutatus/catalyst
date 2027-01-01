require "rails_helper"

RSpec.describe Catalyst::FontAwesome do
  let(:token_env) { described_class::TOKEN_ENV }
  let(:tmp) { Dir.mktmpdir }

  around do |example|
    original = ENV[token_env]
    ENV.delete(token_env)
    example.run
  ensure
    original ? ENV[token_env] = original : ENV.delete(token_env)
    FileUtils.rm_rf(tmp)
  end

  def with_config(mode: :auto, styles: nil)
    allow(Catalyst.config).to receive_messages(font_awesome: mode, font_awesome_styles: styles)
  end

  describe ".variant" do
    it "is Free without a token" do
      with_config
      expect(described_class.variant).to eq(:free)
    end

    it "is Pro with a token" do
      with_config
      ENV[token_env] = "token"
      expect(described_class.variant).to eq(:pro)
    end

    it "stays Free when forced, even with a token" do
      with_config(mode: :free)
      ENV[token_env] = "token"
      expect(described_class.variant).to eq(:free)
    end

    it "fails the build when Pro is forced without a token" do
      with_config(mode: :pro)
      expect { described_class.variant }.to raise_error(described_class::Error, /#{token_env}/)
    end
  end

  describe ".styles" do
    it "drops Pro-only styles from a Free build" do
      with_config(styles: %i[solid light brands])
      expect(described_class.styles(:free)).to eq(%i[solid brands])
    end

    it "accepts style names with underscores or dashes" do
      with_config(styles: [:sharp_solid, "sharp-duotone-solid", :solid])
      expect(described_class.styles(:pro)).to eq(%i[sharp-solid sharp-duotone-solid solid])
    end

    it "defaults to Pro's common styles" do
      with_config
      expect(described_class.styles(:pro)).to include(:light, :duotone)
    end
  end

  describe ".prepare!" do
    before { with_config }

    it "copies Free's webfonts and writes an entry that imports Free with the fallback" do
      allow(described_class).to receive(:work_dir).and_return(tmp)

      expect(described_class.prepare!(tmp)).to eq(:free)

      fonts = Dir.children(File.join(tmp, "catalyst", "webfonts"))
      expect(fonts).to include("fa-solid-900.woff2", "fa-regular-400.woff2", "fa-brands-400.woff2")
      expect(fonts).not_to include(a_string_starting_with("fa-v4compatibility"))

      entry = File.read(described_class.entry_path)
      expect(entry).to include('$fa-font-path: "/catalyst/webfonts";', "fontawesome-free/scss/fontawesome", "_font_awesome_free_fallback")
    end

    it "installs Pro from Font Awesome's registry without writing the token to disk" do
      ENV[token_env] = "secret-token"
      allow(described_class).to receive(:work_dir).and_return(tmp)
      allow(described_class).to receive(:system) do |_command, chdir:|
        pro = File.join(chdir, "node_modules", described_class::PRO_PACKAGE)
        FileUtils.mkdir_p([File.join(pro, "scss"), File.join(pro, "webfonts")])
        %w[fontawesome solid regular light thin duotone brands].each { |style| FileUtils.touch(File.join(pro, "scss", "#{style}.scss")) }
        FileUtils.touch(File.join(pro, "webfonts", "fa-light-300.woff2"))
        true
      end

      expect(described_class.prepare!(tmp)).to eq(:pro)

      npmrc = File.read(File.join(tmp, ".npmrc"))
      expect(npmrc).to include("@fortawesome:registry=https://npm.fontawesome.com/", "${#{token_env}}")
      expect(npmrc).not_to include("secret-token")
      expect(JSON.parse(File.read(File.join(tmp, "package.json"))).dig("dependencies", described_class::PRO_PACKAGE)).to eq(described_class.version)
      expect(Dir.children(File.join(tmp, "catalyst", "webfonts"))).to eq(["fa-light-300.woff2"])
      entry = File.read(described_class.entry_path)
      expect(entry).to include("fontawesome-pro/scss/light")
      expect(entry).not_to include("_font_awesome_free_fallback")
    end

    it "reports a failed Pro install" do
      ENV[token_env] = "bad-token"
      allow(described_class).to receive_messages(work_dir: tmp, system: false)

      expect { described_class.prepare!(tmp) }.to raise_error(described_class::Error, /valid Pro package token/)
    end
  end

  it "rejects an unknown mode" do
    expect { Catalyst::Configuration.new.font_awesome = :kit }.to raise_error(ArgumentError, /font_awesome/)
  end
end
