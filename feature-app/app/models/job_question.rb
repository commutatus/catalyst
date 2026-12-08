class JobQuestion < ApplicationRecord
  include Trackable

  belongs_to :job, inverse_of: :job_questions
  has_many :job_application_answers, dependent: :destroy

  validates :question, presence: true
end
