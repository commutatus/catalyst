require "rails_helper"
require "catalyst/testing/host_app_run"

RSpec.describe Catalyst::Testing::HostAppRun do
  let(:output) { StringIO.new }
  let(:commands) { [] }
  let(:failing) { nil }
  let(:test_database) { "shop_test" }
  let(:configurations) do
    ActiveRecord::DatabaseConfigurations.new(
      "development" => {"adapter" => "postgresql", "database" => "shop_development"},
      "test" => {"adapter" => "postgresql", "database" => test_database}
    )
  end
  let(:runner) do
    lambda do |command|
      commands << command.drop(2)
      failing.nil? || command.exclude?(failing)
    end
  end

  around do |example|
    Dir.mktmpdir do |dir|
      @root = Pathname(dir)
      write("spec/rails_helper.rb", "")
      example.run
    end
  end

  def write(path, content)
    @root.join(path).dirname.mkpath
    @root.join(path).write(content)
  end

  def run = described_class.new(root: @root, output:, configurations:, runner:).run

  it "seeds an empty database, empties it again and runs the built-in checks before the app's specs" do
    prepare = ["db:create", "db:test:prepare"]

    expect(run).to be_empty
    expect(commands).to eq([prepare, ["db:seed"], prepare, [described_class::BUILT_IN_SPEC, "spec"]])
  end

  it "leaves the built-in checks out when the app runs them in a spec of its own" do
    write("spec/requests/admin_spec.rb", %(it_behaves_like "catalyst pages render", skip: ["Trip"]))
    run

    expect(commands.last).to eq(["spec"])
    expect(output.string).to include("spec/requests/admin_spec.rb")
  end

  context "when the seed fails" do
    let(:failing) { "db:seed" }

    it "still runs the specs and reports the seed" do
      expect(run).to eq(["Seed"])
      expect(commands.last).to include("spec")
    end
  end

  context "when the database cannot be prepared" do
    let(:failing) { "db:test:prepare" }

    it "stops there" do
      expect(run).to eq(["Database"])
      expect(commands.size).to eq(1)
    end
  end

  context "when the test environment uses another environment's database" do
    let(:test_database) { "shop_development" }

    it "refuses to empty it" do
      expect(run).to eq(["Setup"])
      expect(commands).to be_empty
      expect(output.string).to include("shop_development")
    end
  end

  it "asks for a rails_helper when there is none" do
    @root.join("spec/rails_helper.rb").delete

    expect(run).to eq(["Setup"])
    expect(output.string).to include("generate rspec:install")
  end
end
