require "rails_helper"
require "generators/catalyst/hatchbox_generator"

RSpec.describe Catalyst::ConfigDeploySync do
  let(:app_dir) { Dir.mktmpdir }
  let(:marker) { File.join(app_dir, described_class::MARKER_FILE) }

  before do
    allow(described_class).to receive(:app_dir).and_return(app_dir)
    allow(Rails.env).to receive(:development?).and_return(true)
  end

  after { FileUtils.remove_entry(app_dir) }

  it "does not warn an app that never installed the deploy config" do
    expect(described_class).not_to be_installed
    expect { described_class.check_config_deploy_sync! }.not_to output.to_stdout
  end

  it "warns an installed app whose copy is out of date" do
    described_class.sync!
    File.write(File.join(app_dir, ".hatchbox", "pre-build"), "edited")

    expect { described_class.check_config_deploy_sync! }.to output(/Deploy Config is out of date/).to_stdout
  end

  it "stays quiet for an installed app that is up to date" do
    described_class.sync!

    expect(described_class).to be_synced
    expect { described_class.check_config_deploy_sync! }.not_to output.to_stdout
  end

  describe "rails g catalyst:hatchbox" do
    it "copies the scripts and writes the marker" do
      expect { Catalyst::Generators::HatchboxGenerator.start([], destination_root: app_dir) }
        .to output(/Hatchbox deploy scripts copied/).to_stdout

      expect(File).to exist(File.join(app_dir, ".hatchbox", "post-deploy"))
      expect(File.read(marker).strip).to eq(described_class.checksum(described_class::SOURCE_DIR))
    end
  end

  it "ships no company hosts or org defaults in the scripts" do
    contents = Dir.glob(File.join(described_class::SOURCE_DIR, "**", "*"), File::FNM_DOTMATCH)
      .select { |path| File.file?(path) }.map { |path| File.read(path) }.join("\n")

    expect(contents).not_to match(/commutatus|betterplatforms|cm-errors|CM Admin/i)
  end
end
