require "rails_helper"

RSpec.describe "catalyst_show", type: :request do
  let!(:user) { catalyst_sign_in }
  let(:leave_type) { FactoryBot.create(:leave_type, name: "Casual", annual_quota: 12) }

  def failure_message
    yield
    raise "expected the expectation to fail"
  rescue RSpec::Expectations::ExpectationNotMetError => e
    e.message
  end

  it "opens the record's show page" do
    show = catalyst_show(leave_type)

    expect(request.path).to eq("/catalyst/leave_types/#{leave_type.id}")
    expect(show.response).to have_http_status(:ok)
    expect(show.field_names).to include("name", "status", "annual_quota")
  end

  it "ignores the fields of a modal form on the page, which carry the same attributes" do
    body = <<~HTML
      <div class="card-info" data-ct-field-name="name"><p class="card-info__description">Casual</p></div>
      <div class="col" data-ct-field-name="status" data-ct-field-type="single_select"><select></select></div>
    HTML
    show = Catalyst::Testing::ShowPage.new(Catalyst::Model.find_by(name: "LeaveType"), leave_type, Struct.new(:body).new(body))

    expect(show.field_names).to eq(["name"])
  end

  it "opens a tab" do
    catalyst_show(user, tab: :user_tokens)

    expect(request.path).to eq("/catalyst/users/#{user.id}/user_tokens")
  end

  it "opens the page as the user given in as:" do
    viewer = FactoryBot.create(:user, ct_role: catalyst_role(LeaveType => %i[index]))

    expect(catalyst_show(leave_type, as: viewer)).to be_denied
  end

  it "raises on a tab the model does not declare" do
    expect { catalyst_show(user, tab: :payments) }.to raise_error(
      ArgumentError, "User has no catalyst tab :payments. Declared: :employee_leave_balances, :show, :user_tokens"
    )
  end

  describe "have_field" do
    let(:show) { catalyst_show(leave_type) }

    it "matches a shown field, optionally with its value" do
      expect(show).to have_field(:name)
      expect(show).to have_field(:name).with_value("Casual")
      expect(show).to have_field(:annual_quota).with_value(/\A12\z/)
    end

    it "does not match a field its display_if hides" do
      expect(show).not_to have_field(:maximum_carry_forward_quota)
      expect(catalyst_show(FactoryBot.create(:leave_type, :carry_forward))).to have_field(:maximum_carry_forward_quota).with_value("5")
    end

    it "fails with the value shown" do
      message = failure_message { expect(show).to have_field(:name).with_value("Sick") }

      expect(message).to eq(%(expected field :name on the LeaveType show page to show "Sick", but it shows "Casual"))
    end

    it "fails with the fields shown" do
      message = failure_message { expect(show).to have_field(:expiry_days) }

      expect(message).to start_with("expected the LeaveType show page to show field :expiry_days, but it shows :name, :status")
    end

    it "fails negated" do
      message = failure_message { expect(show).not_to have_field(:name).with_value("Casual") }

      expect(message).to eq(%(expected the LeaveType show page not to show field :name as "Casual", but it does))
    end

    it "raises on a field the show page does not declare" do
      expect { expect(show).to have_field(:total) }.to raise_error(
        ArgumentError, /LeaveType has no catalyst show field :total\. Declared: .*:name.*:status/
      )
    end
  end

  describe "have_tab" do
    it "matches the tabs shown for the record" do
      expect(catalyst_show(user)).to have_tab(:user_tokens).and have_tab(:employee_leave_balances).and have_tab(:show)
    end

    it "does not match a tab its display_if hides" do
      inactive = FactoryBot.create(:demo_form, is_active: false, user:)

      expect(catalyst_show(inactive)).not_to have_tab(:constant_maps)
    end

    it "fails with the tabs shown" do
      inactive = FactoryBot.create(:demo_form, is_active: false, user:)

      message = failure_message { expect(catalyst_show(inactive)).to have_tab(:constant_maps) }

      expect(message).to eq("expected the DemoForm page to have tab :constant_maps, but it has :show, :sub_forms")
    end

    it "fails negated" do
      message = failure_message { expect(catalyst_show(user)).not_to have_tab(:user_tokens) }

      expect(message).to eq("expected the User page not to have tab :user_tokens, but it does")
    end

    it "raises on an undeclared tab" do
      expect { expect(catalyst_show(user)).to have_tab(:payments) }.to raise_error(ArgumentError, /User has no catalyst tab :payments/)
    end
  end

  describe "association tabs" do
    let(:employee) { FactoryBot.create(:user) }
    let(:calendar_year) { Constant.find_or_create_by!(name: Date.current.year.to_s, constant_type: :calendar_year) }
    let!(:balance) { FactoryBot.create(:employee_leave_balance, user: employee, leave_type:, calendar_year:, total_credited: 20) }
    let!(:other_balance) { FactoryBot.create(:employee_leave_balance, user:, leave_type:, calendar_year:, total_credited: 5) }
    let(:tab) { catalyst_show(employee, tab: :employee_leave_balances) }

    it "lists the associated records" do
      expect(tab).to list_records(balance)
      expect(tab).not_to list_records(other_balance)
      expect(tab).to list_count(1)
    end

    it "reads the columns the tab declares" do
      expect(tab).to have_column(:total_credited).with_value(balance, "20.0")
    end

    it "names the associated model in failure messages" do
      message = failure_message { expect(tab).to list_records(other_balance) }

      expect(message).to start_with("expected the EmployeeLeaveBalance list to show exactly records #{other_balance.id}")
    end

    it "raises on a column the tab does not declare" do
      expect { expect(tab).to have_column(:secret) }.to raise_error(
        ArgumentError, /User has no catalyst employee_leave_balances column :secret\. Declared: /
      )
    end
  end
end
