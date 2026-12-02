require "rails_helper"

RSpec.describe JobApplication, type: :model do
  let(:user) { FactoryBot.create(:user) }
  let(:job) { FactoryBot.create(:job) }
  let!(:required_question) { FactoryBot.create(:job_question, job:, question: "Why do you want this job?") }
  let!(:optional_question) { FactoryBot.create(:job_question, :optional, job:, question: "Anything else?") }

  def build_application(answers = {})
    application = described_class.new(job:, user:)
    answers.each do |job_question, answer|
      application.job_application_answers.build(job_question:, answer:)
    end
    application
  end

  describe "validations" do
    it "is valid when all required questions are answered" do
      expect(build_application(required_question => "I love it")).to be_valid
    end

    it "is invalid when a required question is not answered" do
      application = build_application(optional_question => "Nope")

      expect(application).not_to be_valid
      expect(application.errors[:base]).to include("Please answer the required questions: Why do you want this job?")
    end

    it "is invalid when the job is not open" do
      job.closed!

      application = build_application(required_question => "I love it")

      expect(application).not_to be_valid
      expect(application.errors[:job]).to include("is not open for applications")
    end

    it "allows a user to apply only once per job" do
      build_application(required_question => "First").save!

      duplicate = build_application(required_question => "Second")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:user_id]).to include("has already applied for this job")
    end

    it "rejects answers to questions from another job" do
      other_question = FactoryBot.create(:job_question)

      application = build_application(required_question => "I love it", other_question => "Wrong job")

      expect(application).not_to be_valid
      expect(application.errors[:"job_application_answers.job_question"]).to include("does not belong to this job")
    end
  end

  describe "#build_answers_for_questions" do
    it "builds an answer for each unanswered job question" do
      application = build_application(required_question => "Answered")

      application.build_answers_for_questions

      expect(application.job_application_answers.map(&:job_question)).to contain_exactly(required_question, optional_question)
    end
  end

  describe "applicant" do
    after { Current.user = nil }

    it "defaults the applicant to the current user" do
      Current.user = user
      application = described_class.new(job:)
      application.job_application_answers.build(job_question: required_question, answer: "Yes")

      application.save!

      expect(application.user).to eq(user)
    end
  end
end
