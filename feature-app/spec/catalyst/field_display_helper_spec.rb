require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::FieldDisplayHelper do
  let(:helper) { Class.new { include Catalyst::ViewHelpers::FieldDisplayHelper }.new }

  describe "#safe_first_column_field_text" do
    it "returns the field value for a plain column" do
      column = double(field_name: "name")
      record = double(name: "Casual")

      expect(helper.safe_first_column_field_text(record, column)).to eq("Casual")
    end

    it "resolves the per-type method for a polymorphic column" do
      associated = double(ct_display_name: "Trip 42")
      record = double(trip: associated)
      column = double(field_name: [{trip: "ct_display_name"}], association_name: :trip)
      allow(Catalyst::Model).to receive(:singular_route_key_for).with(associated.class.name).and_return("trip")

      expect(helper.safe_first_column_field_text(record, column)).to eq("Trip 42")
    end

    it "returns nil when the polymorphic type has no mapped method" do
      record = double(trip: double(ct_display_name: "Trip 42"))
      column = double(field_name: [{car: "name"}], association_name: :trip)
      allow(Catalyst::Model).to receive(:singular_route_key_for).and_return("trip")

      expect(helper.safe_first_column_field_text(record, column)).to be_nil
    end

    it "returns nil when the polymorphic association is blank" do
      record = double(trip: nil)
      column = double(field_name: [{trip: "ct_display_name"}], association_name: :trip)

      expect(helper.safe_first_column_field_text(record, column)).to be_nil
    end
  end

  describe "#show_field_value" do
    it "returns nil for an unmapped polymorphic association type" do
      associated = double(ct_display_name: "Trip 42")
      record = double(trip: associated)
      field = double(field_type: :association, association_name: :trip,
        association_type: "polymorphic", field_name: [{car: "name"}])
      allow(Catalyst::Model).to receive(:singular_route_key_for).and_return("trip")

      expect(helper.show_field_value(record, field)).to be_nil
    end
  end
end
