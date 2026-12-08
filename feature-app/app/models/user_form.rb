class UserForm < ApplicationRecord
  self.table_name = "demo_forms"

  include CustomFilterScopes
  include Catalyst::Admin::UserForm

  enum :status, {draft: 0, published: 1, rejected: 2, archived: 3}

  belongs_to :user
  belongs_to :currency, class_name: "Constant", optional: true

  validates :name, presence: true
  # Age validation removed to allow testing null handling in sorting
end
