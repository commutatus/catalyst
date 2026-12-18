require "rails_helper"

RSpec.describe "Job applications", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  it "creates a job listing with questions" do
    visit "/catalyst/jobs/new"

    within "#new_job" do
      fill_in "job_title", with: "Backend Engineer"
      fill_in "job_description", with: "Build APIs"
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      click_button "+ Add Question"
      click_button "+ Add Question"

      question_selector = "input[name^='job[job_questions_attributes]'][name$='[question]']"
      expect(page).to have_css(question_selector, count: 2)
      question_inputs = all(question_selector)
      question_inputs[0].fill_in with: "Why do you want to join?"
      question_inputs[1].fill_in with: "Share your portfolio link"
      all("input[type='checkbox'][name^='job[job_questions_attributes]'][name$='[is_required]']")[1].set(false)
    end

    click_button "Submit"

    expect(page).to have_content("Job was created.")
    job = Job.last
    expect(job.title).to eq("Backend Engineer")
    expect(job.job_questions.pluck(:question, :is_required)).to eq([
      ["Why do you want to join?", true],
      ["Share your portfolio link", false]
    ])
    expect(page).to have_content("Why do you want to join?")
  end

  it "blocks submission and flags the upload when the required file is missing" do
    visit "/catalyst/jobs/new"

    within "#new_job" do
      fill_in "job_title", with: "Backend Engineer"
      fill_in "job_description", with: "Build APIs"
    end

    expect { click_button "Submit" }.not_to change(Job, :count)

    within("[data-controller='single-file-upload']") do
      expect(page).to have_css("label.ct-file-upload-label.is-invalid", visible: :all)
    end
  end

  context "when applying for a job" do
    let!(:job) { FactoryBot.create(:job, title: "Product Designer") }
    let!(:required_question) { FactoryBot.create(:job_question, job:, question: "Why do you want to join?") }
    let!(:optional_question) { FactoryBot.create(:job_question, :optional, job:, question: "Share your portfolio link") }

    def open_application_form
      visit "/catalyst/jobs/#{job.id}"
      within("ul.tabs") { click_link "Applications" }
      click_on "Add", match: :first
      expect(page).to have_content("Apply for Job")
    end

    it "submits an application with answers to the job questions" do
      open_application_form

      expect(page).to have_field("job_application_job_title", with: "Product Designer", disabled: true)
      answer_inputs = all("textarea[name^='job_application[job_application_answers_attributes]'][name$='[answer]']")
      expect(answer_inputs.size).to eq(2)
      answer_inputs[0].fill_in with: "I love design"
      answer_inputs[1].fill_in with: "https://example.com/portfolio"

      click_button "Submit"

      expect(page).to have_content("Job Application was created.")
      application = JobApplication.last
      expect(application.job).to eq(job)
      expect(application.user).to eq(user)
      expect(application.job_application_answers.map { |answer| [answer.question, answer.answer] }).to eq([
        ["Why do you want to join?", "I love design"],
        ["Share your portfolio link", "https://example.com/portfolio"]
      ])
      expect(page).to have_content("1 job application found")
      expect(page).to have_content(user.full_name)

      visit "/catalyst/job_applications/#{application.id}"
      expect(page).to have_content("Why do you want to join?")
      expect(page).to have_content("I love design")
    end

    it "shows an error when a required question is not answered" do
      open_application_form

      expect { click_button "Submit" }.not_to change(JobApplication, :count)

      expect(page).to have_content("Please answer the required questions: Why do you want to join?")
    end
  end
end
