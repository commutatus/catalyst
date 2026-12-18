require "rails_helper"

RSpec.describe Catalyst::Model, "#inline_editable_field" do
  let(:job_model) { described_class.find_by(name: "Job") }

  it "returns the definition from the view that was edited" do
    expect(job_model.inline_editable_field("status", "index")).to be_a(Catalyst::Models::Column)
    expect(job_model.inline_editable_field("status", "show")).to be_a(Catalyst::Models::Field)
  end

  it "falls back to the first definition when no view is given" do
    expect(job_model.inline_editable_field("status")).to eq(job_model.inline_editable_field("status", "index"))
  end

  it "names the view a field belongs to" do
    expect(job_model.inline_edit_action_for(job_model.inline_editable_field("status", "show"))).to eq("show")
  end
end
