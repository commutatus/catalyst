class CmPlatformSetting < ApplicationRecord
  has_paper_trail

  include CmAdmin::CmPlatformSetting

  has_one_attached :file

  validates :name, :slug, presence: true, uniqueness: { case_sensitive: false }

  belongs_to :category, class_name: 'Constant', optional: true
  belongs_to :created_by, polymorphic: true, optional: true
  belongs_to :updated_by, polymorphic: true, optional: true

  before_validation :update_slug
  after_create :set_created_by, :set_updated_by
  after_update :set_updated_by
  delegate :name, to: :category, allow_nil: true, prefix: true

  def created_by_name
    created_by.respond_to?(:full_name) ? created_by.full_name : created_by&.first_name
  end

  def updated_by_name
    updated_by.respond_to?(:full_name) ? updated_by.full_name : updated_by&.first_name
  end

  def self.add_cm_default_settings
    email_category = find_or_create_category('Emails')
    login_page_category = find_or_create_category('Login Page')
    notification_category = find_or_create_category('Notifications')
    [
      { name: 'Project Name', description: 'The title used to identify your project across the system.',
        value: Rails.application.config.x.project_settings.name },
      { name: 'Project Slug', description: 'The slug used to identify your project across the system.',
        value: Rails.application.config.x.project_settings.slug },
      { name: 'Logo URL', description: 'The URL of the logo which is applied in the sidebar.',
        value: Rails.application.config.x.project_settings.logo_url },
      { name: 'Favicon URL', description: 'The URL of the favicon.',
        value: Rails.application.config.x.project_settings.favicon_url },
      { name: 'Default Email', description: 'The primary email address used for notifications and communication.',
        value: Rails.application.config.x.project_settings.default_from_email, category_id: email_category&.id },
      { name: 'Login Layout', description: 'The layout style for login pages (Background Image or Split Screen).',
        value: 'background_image', category_id: login_page_category&.id },
      { name: 'Login Image', description: 'The background or side image for login pages.',
        category_id: login_page_category&.id },
      { name: 'Slack Channel', description: 'The Slack channel for sending cron job failure notifications (e.g., #cron-jobs).',
        category_id: notification_category&.id },
      { name: 'Slack Bot Token', description: 'The Slack bot token for sending cron job failure notifications',
        category_id: notification_category&.id }
    ].each do |setting|
      CmPlatformSetting.find_or_create_by(setting)
    end
  rescue StandardError => e
    Rails.logger.error "Failed to add default settings: #{e.message}"
  end

  def self.find_or_create_category(name)
    return nil unless ::Constant.respond_to?(:setting_category)

    ::Constant.setting_category.find_or_create_by(name: name)
  end

  def update_slug
    updated_slug = name&.parameterize
    previous_slug_count = ::CmPlatformSetting.where.not(id: id).where(slug: updated_slug).count
    updated_slug = "#{updated_slug}-#{previous_slug_count}" if previous_slug_count.positive?
    self.slug = updated_slug
  end

  def set_created_by
    update_columns(created_by_id: Current.user&.id, created_by_type: Current.user&.class&.name)
  end

  def set_updated_by
    update_columns(updated_by_id: Current.user&.id, updated_by_type: Current.user&.class&.name)
  end
end
