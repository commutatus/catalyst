class JobApplicationAnswer < ApplicationRecord
  include Trackable

  belongs_to :job_application, inverse_of: :job_application_answers
  belongs_to :job_question

  validates :job_question_id, uniqueness: {scope: :job_application_id}
  validate :job_question_must_belong_to_job

  delegate :question, to: :job_question, allow_nil: true

  private

  def job_question_must_belong_to_job
    return if job_question.blank? || job_application&.job_id.blank?

    errors.add(:job_question, "does not belong to this job") if job_question.job_id != job_application.job_id
  end
end
