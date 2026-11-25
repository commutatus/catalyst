require "rails_helper"

RSpec.describe "Nested form field visibility", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:job) { FactoryBot.create(:job, title: "Backend Engineer") }
  let!(:question) { FactoryBot.create(:job_question, job: job, question: "Why do you want to join?") }

  before do
    login_as(user)
  end

  it "shows the type-specific field only for the matching question type, without collapsing the nested form" do
    visit "/cm_admin/jobs/#{job.id}/edit"

    row = page.find("tr.nested-fields", match: :first)
    rating_scale = row.find("input[name$='[rating_scale]']", visible: :all)
    content = rating_scale.find(:xpath, "ancestor::div[contains(@class,'nested-field-content')][1]", visible: :all)
    expect(content[:class]).to include("hidden")
    expect(rating_scale.find(:xpath, "ancestor::td[1]", visible: :all)[:class]).not_to include("hidden")

    row.find("select[name$='[question_type]']").select "Rating"

    expect(rating_scale).to be_visible
    expect(row[:class]).not_to include("hidden")
    expect(row).to be_visible
    expect(page.find_field("job_title")).to be_visible

    row.find("select[name$='[question_type]']").select "Text"

    content = rating_scale.find(:xpath, "ancestor::div[contains(@class,'nested-field-content')][1]", visible: :all)
    expect(content[:class]).to include("hidden")
    expect(rating_scale.find(:xpath, "ancestor::td[1]", visible: :all)[:class]).not_to include("hidden")
  end

  it "creates a new nested record with a rating question added after page load" do
    visit "/cm_admin/jobs/#{job.id}/edit"

    click_button "+ Add Question"

    new_row = page.all("tr.nested-fields").last
    new_row.find("select[name$='[question_type]']").select "Rating"
    new_row.find("input[name$='[question]']").fill_in with: "Rate your overall experience"
    new_row.find("input[name$='[rating_scale]']").fill_in with: "5"
    expect(new_row).to be_visible

    fill_in "job_title", with: "Backend Engineer"
    attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

    click_button "Submit"
    expect(page).to have_content("Job was updated")

    rating_question = job.reload.job_questions.find_by(question: "Rate your overall experience")
    expect(rating_question.question_type).to eq("rating")
    expect(rating_question.rating_scale).to eq(5)
    expect(page).to have_content("Rate your overall experience")
  end
end
