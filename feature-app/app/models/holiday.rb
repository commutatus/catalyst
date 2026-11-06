class Holiday < ApplicationRecord
  has_paper_trail

  include CmAdmin::Holiday

  validates :name, :date, presence: true
  validates :date, uniqueness: true
end
