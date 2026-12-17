require "rails_helper"

RSpec.describe "Project planning forms", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  it "creates a project with a task and persists custom field values from the nested form" do
    visit "/catalyst/projects/new"
    fill_in "project_name", with: "Customer success workspace"
    fill_in "project_intake_reference", with: "INTAKE-501"
    click_button "+ Add Task"
    within ".nested-fields" do
      find('input[name$="[title]"]').fill_in with: "Design the help center"
      find('input[name$="[external_ticket]"]').fill_in with: "HELP-101"
      find('textarea[name$="[instructions]"]').fill_in with: "Include search and keyboard navigation"
      select_combobox_option("Design", '[data-ct-id="workstream"]')
      select_combobox_option("Business hours", '[data-ct-id="support_window"]')
    end
    click_button "Submit"

    expect(page).to have_content("Project was created")
    project = Project.find_by!(name: "Customer success workspace")
    expect(project.intake_reference).to eq("INTAKE-501")
    expect(project.tasks.sole).to have_attributes(title: "Design the help center", external_ticket: "HELP-101", support_window: "business_hours", workstream: "design")
  end

  it "saves and clears checklist selections independently in nested task rows" do
    project = FactoryBot.create(:project)
    first_task = FactoryBot.create(:task, project:, title: "Review design")
    second_task = FactoryBot.create(:task, project:, title: "Review implementation", position: 2)
    visit "/catalyst/projects/#{project.id}/edit"

    within all(".nested-fields").first do
      find("label.ct-checkbox-label", exact_text: "Peer review").click
    end
    within all(".nested-fields").last do
      find("label.ct-checkbox-label", exact_text: "Documentation").click
    end
    click_button "Submit"

    expect(page).to have_content("Project was updated")
    expect(first_task.reload.required_checks).to eq(["peer_review"])
    expect(second_task.reload.required_checks).to eq(["documentation"])

    visit "/catalyst/projects/#{project.id}/edit"
    within all(".nested-fields").first do
      find("label.ct-checkbox-label", exact_text: "Peer review").click
    end
    click_button "Submit"

    expect(page).to have_content("Project was updated")
    expect(first_task.reload.required_checks).to be_empty
    expect(second_task.reload.required_checks).to eq(["documentation"])
  end

  it "filters static and remote unique options while adding tasks to an existing project" do
    project = FactoryBot.create(:project)
    first_user, second_user, available_user = FactoryBot.create_list(:user, 3)
    FactoryBot.create(:task, project:, title: "Design account settings", workstream: "design", deliverable_formats: ["prototype"], users: [first_user])
    FactoryBot.create(:task, project:, title: "Build account settings", workstream: "engineering", deliverable_formats: ["api_specification"], users: [second_user], position: 2)
    visit "/catalyst/projects/#{project.id}/edit"
    click_button "+ Add Task"
    expect(page).to have_css(".nested-fields", count: 3)

    within all(".nested-fields").last do
      find('input[name$="[title]"]').fill_in with: "Test account settings"
      select = combobox_for('[data-ct-id="workstream"]')
      menu = open_combobox_menu(select)
      expect(menu).to have_no_css('.menu-item[data-bs-value="design"]')
      expect(menu).to have_no_css('.menu-item[data-bs-value="engineering"]')
      menu.find('.menu-item[data-bs-value="testing"]').click

      select = combobox_for('[data-ct-id="deliverable_formats"]')
      menu = open_combobox_menu(select)
      expect(menu).to have_no_css('.menu-item[data-bs-value="prototype"]')
      expect(menu).to have_no_css('.menu-item[data-bs-value="api_specification"]')
      menu.find('.menu-item[data-bs-value="checklist"]').click
      select.find(".combobox-toggle").click

      select = combobox_for('[data-ct-id="user_ids"]')
      menu = open_combobox_menu(select)
      expect(menu).to have_css(".menu-item[data-bs-value='#{available_user.id}']")
      expect(menu).to have_no_css(".menu-item[data-bs-value='#{first_user.id}']")
      expect(menu).to have_no_css(".menu-item[data-bs-value='#{second_user.id}']")
      menu.find(".menu-item[data-bs-value='#{available_user.id}']").click
      select.find(".combobox-toggle").click
    end
    click_button "Submit"

    expect(page).to have_content("Project was updated")
    task = project.tasks.find_by!(title: "Test account settings")
    expect(task).to have_attributes(workstream: "testing", deliverable_formats: ["checklist"])
    expect(task.users).to contain_exactly(available_user)
  end
end
