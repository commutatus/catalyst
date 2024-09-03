class Role < ApplicationRecord
  include CmAdmin::Role

  has_many :permissions

  has_paper_trail
end
