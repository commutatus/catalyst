class CmRole < ApplicationRecord
  include CmAdmin::CmRole

  has_many :cm_permissions

  validates :name, uniqueness: true, presence: true
  validate :valid_default_redirect_path
  
  enum :access_level, [:root, :general]

  has_paper_trail

  private

  def valid_default_redirect_path
    return if default_redirect_path.blank?

    begin
      Rails.application.routes.recognize_path(default_redirect_path)
    rescue ActionController::RoutingError
      errors.add(:default_redirect_path, 'should be valid rails path')
    end
  end
end
