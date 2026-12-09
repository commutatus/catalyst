require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::EnumHelper do
  let(:view) { Object.new.extend(Catalyst::ViewHelpers) }

  it "returns titleized pairs for a model's enum column" do
    expect(view.duration_type_for_select(nil, nil))
      .to eq([["One Day", "one_day"], ["Half Day", "half_day"], ["Multiple Days", "multiple_days"]])
  end

  it "responds to generated select helpers" do
    expect(view).to respond_to(:duration_type_for_select)
  end

  it "uses the record's class when several models share the enum column" do
    record = Job.new
    expect(view.status_for_select(record, :status)).to eq(Job.statuses.keys.map { |key| [key.titleize, key] })
  end

  it "raises NoMethodError for a field no model declares as enum" do
    expect { view.not_a_real_field_for_select(nil, nil) }.to raise_error(NoMethodError)
    expect(view).not_to respond_to(:not_a_real_field_for_select)
  end
end
