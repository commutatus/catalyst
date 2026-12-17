class Profile < ApplicationRecord
  include Trackable

  belongs_to :user, inverse_of: :profile
  has_one_attached :avatar

  normalizes :alternate_email, with: ->(email) { email&.downcase }

  validates :user_id, uniqueness: true
  validates :job_title, presence: true
  validates :alternate_email, email: true, uniqueness: true, allow_blank: true
  validates :time_zone, inclusion: {in: ActiveSupport::TimeZone.all.map(&:name)}, allow_blank: true
  validate :birth_date_is_not_in_the_future

  after_create :set_formatted_id

  delegate :full_name, to: :user, prefix: true

  def ct_display_name = user_full_name

  include Catalyst::Admin::Profile

  private

  def birth_date_is_not_in_the_future
    errors.add(:birth_date, "cannot be in the future") if birth_date && birth_date > Date.current
  end

  def set_formatted_id
    update_column(:formatted_id, "PROFILE - #{id}")
  end
end
