require "rails_helper"

RSpec.describe Catalyst::Models::Sort, ".keyset_order" do
  let(:ct_model) { Catalyst::Model.find_by(name: "UserForm") }

  def keyset_order(sort_params) = described_class.keyset_order(ct_model:, sort_params:)

  it "orders by a not null column with the primary key as tiebreaker" do
    expect(keyset_order({"updated_at" => {"dir" => "asc"}})).to eq({updated_at: :asc, id: :asc})
  end

  it "uses the default sort without sort params" do
    expect(keyset_order(nil)).to eq({created_at: :desc, id: :desc})
  end

  it "has no keyset for a sort run by a custom scope" do
    expect(keyset_order({"status" => {"dir" => "asc"}})).to be_nil
  end

  it "has no keyset for an enum column" do
    ct_model.sort_columns.find { _1.column == "status" }.then { |sort| allow(sort).to receive(:sort_with).and_return(nil) }

    expect(keyset_order({"status" => {"dir" => "asc"}})).to be_nil
  end

  it "has no keyset for a model without a single-column primary key" do
    allow(ct_model.ar_model).to receive(:primary_key).and_return(nil, %w[a b])

    expect(keyset_order(nil)).to be_nil
    expect(keyset_order(nil)).to be_nil
  end
end
