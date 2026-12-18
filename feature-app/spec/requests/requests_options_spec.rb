require "rails_helper"

RSpec.describe "Dependent select options", type: :request do
  before { allow(Rails.logger).to receive(:warn).and_call_original }

  def get_options(helper_method, **params)
    get "/catalyst/requests/options", params:,
      headers: {"Accept" => "application/json", "X-CT-Helper-Method" => helper_method}
  end

  def sign_in_with(permissions)
    catalyst_sign_in FactoryBot.create(:user, ct_role: catalyst_role(permissions))
  end

  def expect_rejected(name)
    expect(response).to have_http_status(:ok), "expected #{name} to return 200, got #{response.status}"
    expect(response.parsed_body).to eq([]), "expected #{name} to return no options"
    expect(Rails.logger).to have_received(:warn).with("Helper method not allowed: #{name.inspect}")
  end

  context "when the role has a permission on a model that declares the helper" do
    let!(:user) { sign_in_with(LeaveRequest => %i[index]) }

    it "returns the helper's options" do
      leave_type = FactoryBot.create(:leave_type)

      get_options("select_options_for_leave_type")

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include([leave_type.name, leave_type.id])
    end

    it "passes the parent field and value to the helper" do
      Catalyst::CustomHelper.define_method(:select_options_for_spec_city) { |field, value| [[field, value]] }
      allow(Catalyst::HelperMethodAllowlist).to receive(:declared_helpers)
        .and_return({select_options_for_spec_city: Set["LeaveRequest"]})

      get_options("select_options_for_spec_city", parent_field: "country_id", parent_value: "1")

      expect(response.parsed_body).to eq([%w[country_id 1]])
    ensure
      Catalyst::CustomHelper.remove_method(:select_options_for_spec_city)
    end

    # Declaring the names on an accessible model leaves the method allowlist as the only check that can refuse them.
    # The last three are public helpers of the real view context, outside the option helper modules.
    %w[instance_eval eval send public_send system content_tag available_locales select_options_for_ct_user_groups].each do |name|
      it "refuses #{name} even when an accessible model declares it" do
        allow(Catalyst::HelperMethodAllowlist).to receive(:declared_helpers).and_return({name.to_sym => Set["LeaveRequest"]})
        expect(Catalyst::HelperMethodAllowlist.accessible_declaring_model?(name.to_sym, user)).to be(true)

        get_options(name, parent_field: "1 + 1")

        expect_rejected(name)
      end
    end

    it "refuses a controller method" do
      get_options("set_current_user_permission")

      expect_rejected("set_current_user_permission")
    end
  end

  it "refuses a helper declared only on models the role has no permission on" do
    sign_in_with(Job => %i[index])

    get_options("select_options_for_leave_type")

    expect_rejected("select_options_for_leave_type")
  end
end
