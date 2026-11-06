class ConstantMap < ApplicationRecord
  belongs_to :constant
  belongs_to :mappable, polymorphic: true

  has_one_attached :file

  validates :constant_id, uniqueness: {scope: %i[mappable_id mappable_type]}
end
