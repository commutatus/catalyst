require "rails_helper"
require_relative "../../support/sandboxed_example_groups"

RSpec.describe "a catalyst host app", type: :request do
  include SandboxedExampleGroups

  def descriptions(**options)
    sandboxed_group { it_behaves_like "a catalyst host app", **options }.descendant_filtered_examples.map(&:description)
  end

  it "runs every check for the app's own models" do
    expect(descriptions).to include(
      "DemoForm only references things that exist", "renders DemoForm#index", "filters DemoForm by status", "filters UserForm by search",
      "runs DemoForm#approve"
    )
  end

  it "leaves the engine's models to Catalyst's own suite" do
    expect(descriptions.grep(/Catalyst::/)).to be_empty
  end

  it "skip: leaves a model out of the page and filter checks, but still checks its definition" do
    names = descriptions(skip: ["DemoForm"])

    expect(names).to include("DemoForm only references things that exist", "renders BlogPost#index")
    expect(names.grep(/\A(renders DemoForm#|filters DemoForm )/)).to be_empty
  end

  describe "a model with no record" do
    def results(example_name, *, **)
      group = sandboxed_group(type: :request) do
        define_method(:catalyst_record_for) { |_ct_model| }
        it_behaves_like(example_name, *, **)
      end
      group.run(RSpec::Core::NullReporter)
      group.descendant_filtered_examples.to_h { |example| [example.description, example.execution_result] }
    end

    it "fails the pages that show or list records, and names the missing factory" do
      pages = results("catalyst pages render", only: %w[LeaveType#index LeaveType#new LeaveType#show])

      expect(pages.transform_values(&:status)).to eq(
        "renders LeaveType#index" => :failed, "renders LeaveType#new" => :passed, "renders LeaveType#show" => :failed
      )
      expect(pages["renders LeaveType#show"].exception.message).to include("no record for LeaveType: add a :leave_type factory or fabricator")
    end

    it "fails the filter and access checks" do
      expect(results("catalyst filters", LeaveRequest).values.map(&:status)).to all(eq(:failed))
      expect(results("catalyst access", LeaveRequest, allowed: []).values.map(&:status)).to all(eq(:failed))
    end

    it "stays pending for the engine's own models" do
      pages = results("catalyst pages render", only: ["Catalyst::Role#show"])

      expect(pages["renders Catalyst::Role#show"].status).to eq(:pending)
    end
  end
end
