require "rails_helper"

RSpec.describe Catalyst::Model, "#filter_records" do
  let(:ct_model) { described_class.find_by(name: "DemoForm") }
  let(:filter_list) do
    [
      Catalyst::Models::Filter.new(db_column_name: :email, filter_type: :string),
      Catalyst::Models::Filter.new(db_column_name: :age, filter_type: :range, options: {default_value: -> { "40 to 60" }})
    ]
  end
  let!(:young) { FactoryBot.create(:demo_form, email: "young@filter.test", age: 20) }
  let!(:old) { FactoryBot.create(:demo_form, email: "old@filter.test", age: 50) }

  def filtered(filters, **options)
    ct_model.filter_records(DemoForm.where(id: [young, old]), filters, filter_list, **options)
  end

  it "applies the declared filters and ignores the others" do
    expect(filtered({string: {email: "young"}, range: {id: "0 to 0"}})).to contain_exactly(young)
  end

  it "accepts the encoded filters of a page URL" do
    expect(filtered(Catalyst::Utils.encode_filter_params(string: {email: "young"}))).to contain_exactly(young)
  end

  it "applies default values only when asked" do
    expect(filtered(nil)).to contain_exactly(young, old)
    expect(filtered(nil, defaults: true)).to contain_exactly(old)
    expect(filtered({range: {age: "10 to 30"}}, defaults: true)).to contain_exactly(young)
  end
end
