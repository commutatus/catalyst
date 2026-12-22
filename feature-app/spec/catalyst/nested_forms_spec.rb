require "rails_helper"

RSpec.describe "Nested forms", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:question_selector) { "input[name^='job[job_questions_attributes]'][name$='[question]']" }

  before do
    login_as(user)
  end

  it "adds rows and drops a removed new row from the submission" do
    visit "/catalyst/jobs/new"

    within "#new_job" do
      fill_in "job_title", with: "Backend Engineer"
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      3.times { click_button "+ Add Question" }
      expect(page).to have_css(question_selector, count: 3)

      questions = all(question_selector)
      questions[0].fill_in with: "First?"
      questions[1].fill_in with: "Second?"
      questions[2].fill_in with: "Third?"

      all("tr.nested-fields")[1].find("[data-action='click->ct-nested-forms#remove']").click
      expect(page).to have_css(question_selector, count: 2)
    end

    # Submits while the removed row is still fading out.
    click_button "Submit"

    expect(page).to have_content("Job was created.")
    expect(Job.last.job_questions.order(:id).pluck(:question)).to eq(["First?", "Third?"])
  end

  it "marks a removed saved row for destruction" do
    job = FactoryBot.create(:job, title: "Product Designer")
    kept = FactoryBot.create(:job_question, job:, question: "Kept?")
    removed = FactoryBot.create(:job_question, job:, question: "Removed?")

    visit "/catalyst/jobs/#{job.id}/edit"

    within "form" do
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      row = find(question_selector) { |input| input.value == "Removed?" }.ancestor("tr.nested-fields")
      row.find("[data-action='click->ct-nested-forms#remove']").click

      expect(page).to have_css(question_selector, count: 1)
      expect(page).to have_field(type: "hidden", with: "1", name: /\[#{removed.id}\]\[_destroy\]/, visible: :all)
    end

    click_button "Submit"

    expect(page).to have_content("Job was updated")
    expect(job.reload.job_questions).to contain_exactly(kept)
  end

  it "checks a checkbox _destroy field when a saved row is removed" do
    job = FactoryBot.create(:job, title: "Product Designer")
    kept = FactoryBot.create(:job_question, job:, question: "Kept?")
    removed = FactoryBot.create(:job_question, job:, question: "Removed?")

    visit "/catalyst/jobs/#{job.id}/edit"

    within "form" do
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      # Host apps may render _destroy as a checkbox, which is only submitted when checked.
      page.execute_script(<<~JS)
        document.querySelectorAll("input[type='hidden'][name$='[_destroy]']").forEach((field) => {
          field.type = "checkbox";
          field.value = "1";
          field.checked = false;
        });
      JS

      row = find(question_selector) { |input| input.value == "Removed?" }.ancestor("tr.nested-fields")
      row.find("[data-action='click->ct-nested-forms#remove']").click

      expect(page).to have_css(question_selector, count: 1)
      expect(page).to have_field(type: "checkbox", checked: true, name: /\[#{removed.id}\]\[_destroy\]/, visible: :all)
    end

    click_button "Submit"

    expect(page).to have_content("Job was updated")
    expect(job.reload.job_questions).to contain_exactly(kept)
  end
end
