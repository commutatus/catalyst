require "rails_helper"

RSpec.describe Catalyst::Actions::Requests::Options do
  include Catalyst::Testing::Helpers

  let(:params) { ActionController::Parameters.new(parent_field: "country_id", parent_value: "1") }
  let(:controller) { Catalyst::RequestsController.new }
  let(:view_context) { Object.new.extend(Catalyst::FilterOptionsHelper, Catalyst::CustomHelper) }

  before do
    allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: FactoryBot.build(:ct_role)))
    allow(controller).to receive(:view_context).and_return(view_context)
    allow(Rails.logger).to receive(:warn)
    # Access to the declaring model is covered by its own examples below and in helper_method_allowlist_spec.
    allow(Catalyst::HelperMethodAllowlist).to receive(:accessible_declaring_model?).and_return(true)
    $catalyst_options_spec_executed = false # rubocop:disable Style/GlobalVars
  end

  def call(helper_method, request_params = params)
    headers = helper_method ? {"X-CT-Helper-Method" => helper_method} : {}
    allow(controller).to receive(:request).and_return(instance_double(ActionDispatch::Request, headers:))
    described_class.new(action: nil, ar_model: nil, params: request_params, controller:).call.formats[:json][:json]
  end

  def executed? = $catalyst_options_spec_executed # rubocop:disable Style/GlobalVars

  context "with a helper in Catalyst::CustomHelper" do
    before do
      Catalyst::CustomHelper.define_method(:select_options_for_spec_city) { |parent_field, parent_value| [[parent_field, parent_value]] }
    end

    after { Catalyst::CustomHelper.remove_method(:select_options_for_spec_city) }

    it "passes the parent field and value to the helper" do
      expect(call("select_options_for_spec_city")).to eq([%w[country_id 1]])
    end
  end

  it "renders options from a Catalyst::FilterOptionsHelper method" do
    expect(call("ct_boolean_filter_options")).to eq([["Yes", true], ["No", false]])
  end

  describe "rejected helper names" do
    let(:code) { "$catalyst_options_spec_executed = true" }

    %w[instance_eval instance_exec eval send public_send __send__ system exec class_eval method].each do |name|
      it "does not call #{name}" do
        payloads = [
          ActionController::Parameters.new(parent_field: code),
          ActionController::Parameters.new(parent_field: code, parent_value: "1"),
          ActionController::Parameters.new(parent_field: "instance_eval", parent_value: code)
        ]

        payloads.each { |payload| expect(call(name, payload)).to eq([]) }
        expect(executed?).to be(false)
        expect(Rails.logger).to have_received(:warn).with(/Helper method not allowed/).exactly(3).times
      end
    end

    it "does not run a shell command" do
      marker = Rails.root.join("tmp", "options_spec_#{SecureRandom.hex(4)}")

      expect(call("system", ActionController::Parameters.new(parent_field: "touch #{marker}"))).to eq([])
      expect(File.exist?(marker)).to be(false)
    end

    it "does not fall back to a private controller method" do
      controller_class = Class.new(Catalyst::RequestsController) do
        private

        def tenant_options(_parent_field, _parent_value)
          $catalyst_options_spec_executed = true # rubocop:disable Style/GlobalVars
          [["Tenant", 1]]
        end
      end
      private_controller = controller_class.new
      allow(private_controller).to receive(:view_context).and_return(view_context)
      allow(private_controller).to receive(:request)
        .and_return(instance_double(ActionDispatch::Request, headers: {"X-CT-Helper-Method" => "tenant_options"}))

      result = described_class.new(action: nil, ar_model: nil, params:, controller: private_controller).call

      expect(result.formats[:json][:json]).to eq([])
      expect(executed?).to be(false)
    end

    it "does not call a view context method outside the option helpers" do
      view_context.define_singleton_method(:tenant_options) { |*| [["Tenant", 1]] }

      expect(call("tenant_options")).to eq([])
    end

    it "does not call Rails helpers mixed into the option helpers" do
      view_context.extend(ActionView::Helpers::TagHelper)

      expect(call("content_tag")).to eq([])
    end

    it "returns an empty array and logs an unknown helper" do
      expect(call("missing_helper")).to eq([])
      expect(Rails.logger).to have_received(:warn).with(%(Helper method not allowed: "missing_helper"))
    end
  end

  it "returns an empty array without the header" do
    expect(call(nil)).to eq([])
  end

  it "returns an empty array for a user without a ct_role" do
    allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil))

    expect(call("ct_boolean_filter_options")).to eq([])
  end

  describe "access to the model that declares the helper" do
    before { allow(Catalyst::HelperMethodAllowlist).to receive(:accessible_declaring_model?).and_call_original }

    it "calls a helper declared on a model the role has a permission on" do
      allow(::Current).to receive(:user).and_return(catalyst_user_with(LeaveRequest => %i[index]))

      expect(call("ct_boolean_filter_options")).to eq([["Yes", true], ["No", false]])
    end

    it "refuses a helper only declared on models the role has no permission on" do
      allow(::Current).to receive(:user).and_return(catalyst_user_with(Job => %i[index]))
      allow(Catalyst::HelperMethodAllowlist).to receive(:declared_helpers)
        .and_return({select_options_for_user: Set["LeaveRequest"]})

      expect(call("select_options_for_user")).to eq([])
    end

    it "refuses a public helper that no field or filter declares" do
      Catalyst::CustomHelper.define_method(:select_options_for_spec_undeclared) { |*| [["Secret", 1]] }
      allow(::Current).to receive(:user).and_return(catalyst_user_with(LeaveRequest => %i[index]))

      expect(call("select_options_for_spec_undeclared")).to eq([])
    ensure
      Catalyst::CustomHelper.remove_method(:select_options_for_spec_undeclared)
    end

    def catalyst_user_with(permissions)
      FactoryBot.create(:user, ct_role: catalyst_role(permissions))
    end
  end
end
