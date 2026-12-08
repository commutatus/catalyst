class Job < ApplicationRecord
  include Trackable
  include Catalyst::Admin::Job

  enum :status, {draft: 0, open: 1, closed: 2}

  has_one_attached :additional_file

  has_many :job_questions, -> { order(:id) }, dependent: :destroy, inverse_of: :job
  has_many :job_applications, dependent: :destroy

  accepts_nested_attributes_for :job_questions, allow_destroy: true, reject_if: ->(attrs) { attrs[:question].blank? }

  validates :title, presence: true

  def questions_count
    job_questions.size
  end

  def applications_count
    job_applications.size
  end
end
