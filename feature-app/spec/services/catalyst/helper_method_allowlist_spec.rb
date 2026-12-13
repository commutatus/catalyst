require "rails_helper"

RSpec.describe Catalyst::HelperMethodAllowlist do
  it "allows public methods of the option helper modules" do
    expect(described_class.resolve("select_options_for_demo_form_status")).to eq(:select_options_for_demo_form_status)
    expect(described_class.resolve(:ct_boolean_filter_options)).to eq(:ct_boolean_filter_options)
  end

  it "rejects reflective and Kernel methods" do
    %w[instance_eval instance_exec eval send public_send __send__ system exec spawn class_eval method tap then]
      .each { |name| expect(described_class.resolve(name)).to be_nil, "expected #{name} to be rejected" }
  end

  it "rejects malformed names" do
    ["", nil, "select options", "A::B", "x=", "`id`", "[]"].each { |name| expect(described_class.resolve(name)).to be_nil }
  end

  context "with a private helper method" do
    before do
      Catalyst::CustomHelper.module_eval do
        private def spec_private_options(*) = []
      end
    end

    after { Catalyst::CustomHelper.remove_method(:spec_private_options) }

    it "rejects it" do
      expect(described_class.resolve("spec_private_options")).to be_nil
    end
  end

  context "with a module included into Catalyst::CustomHelper" do
    let(:shared_options) do
      Module.new do
        def self.name = "SpecSharedOptions"

        def spec_shared_options(*) = []
      end
    end

    before { allow(described_class).to receive(:helper_modules).and_return([Module.new.include(shared_options, ActionView::Helpers::TagHelper)]) }

    it "allows the host's own methods but not Rails helpers" do
      expect(described_class.resolve("spec_shared_options")).to eq(:spec_shared_options)
      expect(described_class.resolve("content_tag")).to be_nil
    end
  end
end
