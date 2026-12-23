require "rails_helper"
require "catalyst/testing/factory_setup"

RSpec.describe Catalyst::Testing::FactorySetup do
  let(:output) { StringIO.new }
  let(:records) { Catalyst::Testing::Records }

  around { |example| Dir.mktmpdir { |dir| @root = Pathname(dir) and example.run } }

  before do
    allow(Catalyst::Testing).to receive(:host_models).and_return(%w[LeaveType Holiday].map { |name| Catalyst::Model.find_by(name:) })
    allow(records).to receive(:reload)
    allow(records).to receive(:existing_name).and_call_original
    allow(records).to receive(:existing_name).with(LeaveType).and_return(nil, :leave_type)
  end

  def run(**) = described_class.new(root: @root, style: :factory_bot, output:, **).run

  it "drafts only the factories that are missing" do
    expect(run).to be_empty
    expect(@root.glob("**/*.rb").map { |path| path.relative_path_from(@root).to_s }).to eq(["spec/factories/leave_types.rb"])
    expect(output.string).to include("created  spec/factories/leave_types.rb", "3 of 3 models can be built")
  end

  it "drafts the user the checks sign in with, even without a catalyst block" do
    allow(records).to receive(:existing_name).with(User).and_return(nil, :user)
    run

    expect(@root.join("spec/factories/users.rb")).to exist
  end

  it "never overwrites a file" do
    path = @root.join("spec/factories/leave_types.rb")
    path.dirname.mkpath
    path.write("# mine")

    run

    expect(path.read).to eq("# mine")
    expect(output.string).to include("exists   spec/factories/leave_types.rb")
  end

  it "lists the models whose factory does not work, with the reason" do
    allow(records).to receive(:create).and_call_original
    allow(records).to receive(:create).with(:holiday).and_raise(ArgumentError, "Date is taken")

    expect(run).to eq("Holiday" => "ArgumentError: Date is taken")
    expect(output.string).to include("2 of 3 models can be built", "Holiday: ArgumentError: Date is taken")
  end

  it "only: covers just the named models, with or without a catalyst block" do
    run(only: %w[Holiday JobQuestion])

    expect(output.string).to include("2 of 2 models can be built")
    expect(output.string).not_to include("LeaveType", "leave_types")
  end

  it "all: covers every model of the app, but not the engine's" do
    allow(records).to receive(:creation_error)
    run(all: true)

    expect(records).to have_received(:creation_error).with(JobQuestion)
    expect(records).not_to have_received(:creation_error).with(Catalyst::Role)
  end

  it "except: leaves a model out, even when another model requires it" do
    allow(records).to receive(:existing_name).with(LeaveRequest).and_return(nil, :leave_request)
    allow(records).to receive(:creation_error)
    run(only: ["LeaveRequest"], except: ["LeaveType"])

    expect(@root.glob("**/*.rb").map { |path| path.basename.to_s }).to eq(["leave_requests.rb"])
  end

  it "rejects a name that is not a model" do
    expect { run(only: %w[Holiday Holidya]) }.to raise_error(ArgumentError, "Not a model: Holidya")
  end

  it "does not keep the records it builds" do
    expect { run }.not_to change { [LeaveType.count, Holiday.count] }
  end
end
