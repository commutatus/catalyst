# A frozen copy of a workflow's steps. Runs point at the version they executed, so a past run can always be explained
# even after the workflow is edited.
class Catalyst::WorkflowVersion < ApplicationRecord
  self.table_name = "ct_workflow_versions"

  include Catalyst::Admin::WorkflowVersion

  belongs_to :workflow, class_name: "Catalyst::Workflow", inverse_of: :versions
  belongs_to :created_by, class_name: Catalyst.config.user_class.to_s, optional: true
  has_many :runs, class_name: "Catalyst::WorkflowRun", foreign_key: :workflow_version_id, inverse_of: :workflow_version,
    dependent: :restrict_with_error

  scope :only_owned, -> { joins(:workflow).where(ct_workflows: {owner_id: ::Current.user&.id}) }

  validates :number, presence: true, uniqueness: {scope: :workflow_id}

  def readonly? = persisted? && !destroyed_by_association

  def definition_pretty = JSON.pretty_generate(definition)

  def created_by_name = created_by.try(:full_name) || created_by.try(:email)

  def step_summary = Array(definition["steps"]).map { |step| step["kind"] }.join(" → ")
end
