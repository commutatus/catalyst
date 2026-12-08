class SubForm < ApplicationRecord
  belongs_to :demo_form
  has_one_attached :attachment

  positioned on: :demo_form
end
