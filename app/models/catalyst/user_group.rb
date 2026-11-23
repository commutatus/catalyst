class Catalyst::UserGroup < ApplicationRecord
  has_and_belongs_to_many :cm_roles, class_name: "Catalyst::Role"

  validates :name, presence: true, uniqueness: true

  def cm_display_name
    name
  end
end
