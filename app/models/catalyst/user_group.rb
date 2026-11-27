class Catalyst::UserGroup < ApplicationRecord
  self.table_name = "ct_user_groups"

  has_and_belongs_to_many :ct_roles, class_name: "Catalyst::Role", join_table: "ct_roles_user_groups",
    foreign_key: :ct_user_group_id, association_foreign_key: :ct_role_id

  validates :name, presence: true, uniqueness: true

  def ct_display_name
    name
  end
end
