class Constant < ApplicationRecord
  has_paper_trail

  validates :name, presence: true

  CONSTANT_TYPES = %i[country currency tag category setting_category].freeze

  include CmAdmin::Constant

  enum :constant_type, CONSTANT_TYPES

  validates :name, :constant_type, presence: true
  validates :position, uniqueness: { scope: :constant_type }, if: -> { position.present? }

  belongs_to :parent, class_name: 'Constant', optional: true
  has_many :children, foreign_key: :parent_id

  positioned on: :constant_type

  delegate :name, to: :parent, prefix: true, allow_nil: true

  scope :constant_type_filter, lambda { |constant_types|
    return nil if constant_types.blank?

    where(constant_type: constant_types)
  }
end
