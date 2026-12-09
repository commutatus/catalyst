class DemoFormDefaultFilterWith < ApplicationRecord
  self.table_name = "demo_forms"

  include CustomFilterScopes
  include Catalyst::Admin::DemoFormDefaultFilterWith

  enum :status, {draft: 0, published: 1, rejected: 2, archived: 3}

  belongs_to :user
  belongs_to :currency, class_name: "Constant", optional: true

  validates :name, :age, presence: true
end
