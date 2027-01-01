require "rails_helper"

RSpec.describe "Tab create permission" do
  def permission_names(**options)
    model = Catalyst::Model.new(User) do
      actions only: []
      show do
        tab :leave_balances, "leave_balances", associated_model: :employee_leave_balances, layout_type: "ct_association_index",
          associated_model_name: "EmployeeLeaveBalance", **options
      end
    end
    model.available_actions.select(&:display_on_permission_page?).map(&:name)
  end

  it "is offered by default" do
    expect(permission_names).to include("new_leave_balances", "export_leave_balances")
  end

  it "is offered when a lambda decides whether the Add button shows" do
    expect(permission_names(allow_create_action: -> { false })).to include("new_leave_balances")
  end

  it "is left out when allow_create_action is false, keeping the tab and its export" do
    names = permission_names(allow_create_action: false)

    expect(names).to include("leave_balances", "export_leave_balances")
    expect(names).not_to include("new_leave_balances")
  end
end
