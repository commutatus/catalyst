require "rails_helper"

RSpec.describe "Denied action modal", type: :system do
  include Catalyst::Testing::Helpers

  let(:role) { catalyst_role(DemoForm => %i[index destroy]) }

  before do
    FactoryBot.create(:demo_form, name: "Draft Record")
    catalyst_sign_in(role:)
  end

  it "shows a toast when the permission was removed after the page loaded" do
    visit "/catalyst/demo_forms"
    find("tr", text: "Draft Record").hover
    find("[data-controller='row-actions'] button", match: :first).click
    expect(page).to have_css("[data-fetch-modal-action-name-value='destroy']")

    role.ct_permissions.where(action_name: "destroy").destroy_all
    role.touch
    find("[data-fetch-modal-action-name-value='destroy']").click

    expect(page).to have_css("#ct-flash-container .toast.theme-danger", text: "You are not authorized to perform this action.")
    expect(page).to have_current_path("/catalyst/demo_forms", ignore_query: true)
  end
end
