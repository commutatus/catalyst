require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::SharedHelper do
  let(:helper) do
    Class.new do
      include Catalyst::ViewHelpers::SharedHelper

      attr_accessor :params
    end.new
  end

  describe "#associated_record_from_params" do
    it "finds an associated record through a configured Catalyst model" do
      associated_record = Object.new
      ct_model = double(ar_model: User)
      helper.params = {"associated_class" => "user", "associated_id" => "42"}

      allow(Catalyst::Model).to receive(:find_by).with(name: "User").and_return(ct_model)
      expect(User).to receive(:find_by).with(id: "42").and_return(associated_record)

      expect(helper.associated_record_from_params).to eq(associated_record)
    end

    it "does not resolve unconfigured classes from request parameters" do
      helper.params = {"associated_class" => "kernel", "associated_id" => "42"}

      expect(Catalyst::Model).to receive(:find_by).with(name: "Kernel").and_return(nil)

      expect(helper.associated_record_from_params).to be_nil
    end

    it "ignores non-string class parameters" do
      helper.params = {"associated_class" => ["Kernel"], "associated_id" => "42"}

      expect(Catalyst::Model).not_to receive(:find_by)

      expect(helper.associated_record_from_params).to be_nil
    end
  end
end
