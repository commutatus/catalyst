class JobApplication < ApplicationRecord
  include Trackable
  include Catalyst::Admin::JobApplication

  belongs_to :job
  belongs_to :user

  has_many :job_application_answers, -> { order(:job_question_id) }, dependent: :destroy, inverse_of: :job_application

  accepts_nested_attributes_for :job_application_answers

  before_validation :assign_applicant, on: :create

  validates :user_id, uniqueness: {scope: :job_id, message: "has already applied for this job"}
  validate :job_must_be_open, on: :create
  validate :required_questions_must_be_answered, on: :create

  delegate :title, :description, to: :job, prefix: true, allow_nil: true
  delegate :full_name, to: :user, prefix: true, allow_nil: true

  def build_answers_for_questions
    return if job.blank?

    answered_question_ids = job_application_answers.map(&:job_question_id)
    job.job_questions.each do |job_question|
      next if answered_question_ids.include?(job_question.id)

      job_application_answers.build(job_question:)
    end
  end

  private

  def assign_applicant
    self.user ||= Current.user
  end

  def job_must_be_open
    errors.add(:job, "is not open for applications") if job.present? && !job.open?
  end

  def required_questions_must_be_answered
    return if job.blank?

    answered_question_ids = job_application_answers.select { |answer| answer.answer.present? }.map(&:job_question_id)
    unanswered = job.job_questions.select { |job_question| job_question.is_required? && answered_question_ids.exclude?(job_question.id) }
    return if unanswered.empty?

    errors.add(:base, "Please answer the required questions: #{unanswered.map(&:question).to_sentence}")
  end
end
