class TaskAssignment < ApplicationRecord
  include Trackable

  belongs_to :task, inverse_of: :task_assignments
  belongs_to :user, inverse_of: :task_assignments

  validates :user_id, uniqueness: {scope: :task_id}
end
