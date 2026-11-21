require "rails_helper"
require "cm_admin/testing/rspec"
require_relative "../../support/sandboxed_example_groups"

RSpec.describe "cm_admin: true metadata" do
  include SandboxedExampleGroups

  it "includes the helpers" do
    result = run_sandboxed_example(cm_admin: true) { expect(self).to respond_to(:cm_admin_sign_in, :cm_admin_role, :cm_admin_path) }

    expect(result.status).to eq(:passed)
  end

  it "does not include the helpers in other groups" do
    result = run_sandboxed_example { expect(self).not_to respond_to(:cm_admin_sign_in) }

    expect(result.status).to eq(:passed)
  end

  it "fails an example in which cm-admin reported a rescued error" do
    result = run_sandboxed_example(cm_admin: true) { CmAdmin.report_error(StandardError.new("column blew up")) }

    expect(result.status).to eq(:failed)
    expect(result.exception.message).to include("cm-admin rescued and reported an error", "StandardError: column blew up")
  end

  it "ignores errors reported by other sources" do
    result = run_sandboxed_example(cm_admin: true) { Rails.error.report(StandardError.new("host app"), source: "host_app") }

    expect(result.status).to eq(:passed)
  end

  it "stops collecting once the example is over" do
    run_sandboxed_example(cm_admin: true) {}

    expect(Rails.error.instance_variable_get(:@subscribers).grep(CmAdmin::Testing::ErrorCollector)).to be_empty
  end

  it "resets Warden after each example" do
    allow(Warden).to receive(:test_reset!).and_call_original

    run_sandboxed_example(cm_admin: true) {}

    expect(Warden).to have_received(:test_reset!)
  end
end
