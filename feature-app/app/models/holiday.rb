class Holiday < ApplicationRecord
  has_paper_trail

  include Catalyst::Admin::Holiday

  validates :name, :date, presence: true
  validates :date, uniqueness: true
end
