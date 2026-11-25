require "rails_helper"
require_relative "../../support/sandboxed_example_groups"

RSpec.describe Catalyst::Testing::RequestHelpers do
  include SandboxedExampleGroups

  def results_of(group)
    group.run(RSpec::Core::NullReporter)
    group.descendant_filtered_examples.map(&:execution_result)
  end

  def collectors = Rails.error.instance_variable_get(:@subscribers).grep(Catalyst::Testing::ErrorCollector)

  it "is included into request specs by the require" do
    result = run_sandboxed_example(type: :request) do
      expect(self).to respond_to(:catalyst_sign_in, :catalyst_role, :catalyst_path, :login_as)
    end

    expect(result.status).to eq(:passed)
  end

  it "is not included into other specs" do
    result = run_sandboxed_example(type: :model) { expect(self).not_to respond_to(:catalyst_sign_in) }

    expect(result.status).to eq(:passed)
  end

  it "can be included by hand" do
    group = sandboxed_group do
      include Catalyst::Testing::RequestHelpers

      it("has the helpers") { expect(self).to respond_to(:catalyst_sign_in) }
    end

    expect(results_of(group).map(&:status)).to eq([:passed])
  end

  describe "the error check" do
    it "fails an example in which cm-admin reported a rescued error" do
      result = run_sandboxed_example(type: :request) { Catalyst.report_error(StandardError.new("column blew up")) }

      expect(result.status).to eq(:failed)
      expect(result.exception.message).to include(
        "cm-admin rescued and reported an error", "StandardError: column blew up", "catalyst_errors: :allow"
      )
    end

    it "ignores errors reported by other sources" do
      result = run_sandboxed_example(type: :request) { Rails.error.report(StandardError.new("host app"), source: "host_app") }

      expect(result.status).to eq(:passed)
    end

    it "is skipped for an example tagged catalyst_errors: :allow" do
      result = run_sandboxed_example(type: :request, catalyst_errors: :allow) { Catalyst.report_error(StandardError.new("expected")) }

      expect(result.status).to eq(:passed)
    end

    it "is skipped for every example of a tagged group, and only for those" do
      group = sandboxed_group(type: :request) do
        context "when an error is expected", catalyst_errors: :allow do
          it("allows it") { Catalyst.report_error(StandardError.new("expected")) }
        end

        it("still checks elsewhere") { Catalyst.report_error(StandardError.new("unexpected")) }
      end

      expect(results_of(group).map(&:status)).to contain_exactly(:passed, :failed)
    end

    it "stops collecting once the example is over, checked or not" do
      run_sandboxed_example(type: :request) {}
      run_sandboxed_example(type: :request, catalyst_errors: :allow) {}

      expect(collectors).to be_empty
    end
  end

  describe "hooks" do
    it "resets Warden after each example" do
      allow(Warden).to receive(:test_reset!).and_call_original

      run_sandboxed_example(type: :request) {}

      expect(Warden).to have_received(:test_reset!).once
    end

    it "run once per example in nested groups" do
      started = []
      allow(Catalyst::Testing::ErrorCollector).to receive(:new).and_wrap_original do |original, **options|
        original.call(**options).tap { |collector| started << collector }
      end
      group = sandboxed_group(type: :request) do
        context "with a nested group" do
          context "and another" do
            it("runs") {}
          end
        end
      end

      results_of(group)

      expect(started.size).to eq(1)
    end

    it "run once per example when a group also includes the module by hand" do
      started = []
      allow(Catalyst::Testing::ErrorCollector).to receive(:new).and_wrap_original do |original, **options|
        original.call(**options).tap { |collector| started << collector }
      end
      group = sandboxed_group(type: :request) do
        include Catalyst::Testing::RequestHelpers

        context "with a nested group" do
          include Catalyst::Testing::RequestHelpers

          it("runs") {}
        end
      end

      results_of(group)

      expect(started.size).to eq(1)
    end
  end

  describe "requiring it late" do
    it "warns when request specs were defined before the require" do
      late_group = sandboxed_group(type: :request) {}

      expect { described_class.warn_if_required_late([late_group]) }.to output(
        /cm_admin\/testing\/rspec was required after request specs were already defined.*spec\/rails_helper\.rb/
      ).to_stderr
    end

    it "stays quiet when only other specs were defined" do
      expect { described_class.warn_if_required_late([sandboxed_group(type: :model) {}]) }.not_to output.to_stderr
    end
  end
end
