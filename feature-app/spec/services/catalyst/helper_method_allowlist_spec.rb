require "rails_helper"

RSpec.describe Catalyst::HelperMethodAllowlist do
  include Catalyst::Testing::Helpers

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

  it "rejects a method defined in an anonymous module" do
    anonymous = Module.new { def spec_anonymous_options(*) = [] }
    allow(described_class).to receive(:helper_modules).and_return([Module.new.include(anonymous)])

    expect(described_class.resolve("spec_anonymous_options")).to be_nil
  end

  describe ".declared_helpers" do
    it "collects helper_method from fields and filters, keyed to the declaring models" do
      declared = described_class.declared_helpers

      expect(declared[:select_options_for_leave_type]).to include("LeaveRequest")
      expect(declared[:select_options_for_active_leave_type]).to include("LeaveRequest")
    end

    it "does not add an entry when a helper is not declared" do
      expect(described_class.declared_helpers[:spec_undeclared_options]).to be_nil
      expect(described_class.declared_helpers).not_to have_key(:spec_undeclared_options)
    end

    it "gives a concurrent caller the complete hash while another thread is still building it" do
      # A different model list makes the cache stale, so the first call has to rebuild it.
      leave_request = Catalyst::Model.find_by(name: "LeaveRequest")
      allow(Catalyst.config).to receive(:catalyst_models).and_return([leave_request])
      concurrent_result = nil
      building = false
      allow(described_class).to receive(:each_helper_method).and_wrap_original do |original, *args, &block|
        unless building
          building = true
          concurrent_result = Thread.new { described_class.declared_helpers }.value
        end
        original.call(*args, &block)
      end

      result = described_class.declared_helpers

      expect(result[:select_options_for_leave_type]).to eq(Set["LeaveRequest"])
      expect(concurrent_result).to eq(result)
    end
  end

  describe ".each_helper_method" do
    it "does not follow a reference to another model" do
      leave_request = Catalyst::Model.find_by(name: "LeaveRequest")
      section = Catalyst::Models::Section.new("Details", nil, leave_request, nil, nil, nil)
      section.section_fields << Catalyst::Models::FormField.new(:status, :single_select, helper_method: :spec_status_options)

      expect { |block| described_class.each_helper_method(section, &block) }.to yield_successive_args(:spec_status_options)
    end
  end

  describe ".resolve_for" do
    let(:allowed_user) { FactoryBot.create(:user, ct_role: catalyst_role(LeaveRequest => %i[index])) }
    let(:other_user) { FactoryBot.create(:user, ct_role: catalyst_role(Job => %i[index])) }

    it "allows a declared helper when the role has a permission on a declaring model" do
      expect(described_class.resolve_for("select_options_for_leave_type", allowed_user)).to eq(:select_options_for_leave_type)
    end

    it "refuses it when the role has no permission on any declaring model" do
      allow(described_class).to receive(:declared_helpers).and_return({select_options_for_leave_type: Set["LeaveRequest"]})

      expect(described_class.resolve_for("select_options_for_leave_type", other_user)).to be_nil
    end

    it "refuses it for a user without a role" do
      expect(described_class.resolve_for("select_options_for_leave_type", FactoryBot.build(:user, ct_role: nil))).to be_nil
    end

    it "refuses a callable helper that nothing declares" do
      expect(described_class.resolve("ct_boolean_filter_options")).to eq(:ct_boolean_filter_options)
      allow(described_class).to receive(:declared_helpers).and_return({})

      expect(described_class.resolve_for("ct_boolean_filter_options", allowed_user)).to be_nil
    end
  end
end
