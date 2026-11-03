class CmPlatformSetting < ApplicationRecord
  has_paper_trail

  UPLOAD_FILE_TYPES = %i[single_file_upload multi_file_upload].freeze

  DEFAULT_SETTINGS = [
    {name: "Project Name", description: "The title used to identify your project across the system.",
     value: Rails.application.config.x.project_settings.name},
    {name: "Project Slug", description: "The slug used to identify your project across the system.",
     value: Rails.application.config.x.project_settings.slug},
    {name: "Logo URL", description: "The URL of the logo which is applied in the sidebar.",
     value: Rails.application.config.x.project_settings.logo_url},
    {name: "Favicon URL", description: "The URL of the favicon.",
     value: Rails.application.config.x.project_settings.favicon_url},
    {name: "Default Email", description: "The primary email address used for notifications and communication.",
     value: Rails.application.config.x.project_settings.default_from_email, category: "Emails"},
    {name: "Login Layout", description: "The layout style for login pages (Background Image or Split Screen).",
     value: "background_image", category: "Login Page", input_type: :single_select,
     collection: %w[background_image split_screen]},
    {name: "Login Image", description: "The background or side image for login pages.",
     category: "Login Page", input_type: :single_file_upload},
    {name: "Lexxy Template", description: "The default Lexxy template.",
     category: "RichText Templates"},
    {name: "CT Bot Greeting", description: "The greeting message shown at the start of every Catalyst AI chat.",
     value: "Hi! How can I help you today?", category: "Catalyst AI"},
    {name: "CT Bot Model", category: "Catalyst AI",
     description: "The OpenRouter model ID used by Catalyst AI (e.g. openai/gpt-5.6). Leave blank for the default."},
    {name: "CT Bot Queue", description: "The Sidekiq queue used to process Catalyst AI replies.",
     value: "default", category: "Catalyst AI"},
    {name: "CT Bot Transcription Model", category: "Catalyst AI",
     description: "The OpenRouter model ID used by Catalyst AI for transcription (e.g. openai/gpt-5.6). Leave blank for the default."},
    {name: "Enable User Groups",
     description: "When on, roles can be mapped to user groups and role dropdowns filter by the selected user group. " \
       "Create the user groups and map roles first — dropdowns are empty for a user group that has no roles or doesn't exist.",
     value: false, input_type: :switch}
  ].freeze

  PROJECT_SETTINGS_SLUG_MAP = {
    "project-name" => :name,
    "project-slug" => :slug,
    "logo-url" => :logo_url,
    "favicon-url" => :favicon_url,
    "default-email" => :default_from_email
  }.freeze

  include CmAdmin::CmPlatformSetting

  has_one_attached :file

  validates :name, :slug, presence: true, uniqueness: {case_sensitive: false}

  belongs_to :category, class_name: "Constant", optional: true
  belongs_to :created_by, polymorphic: true, optional: true
  belongs_to :updated_by, polymorphic: true, optional: true

  before_validation :update_slug
  after_create :set_created_by, :set_updated_by
  after_update :set_updated_by
  after_commit :sync_project_setting_to_config
  delegate :name, to: :category, allow_nil: true, prefix: true

  def created_by_name
    created_by.respond_to?(:full_name) ? created_by.full_name : created_by&.first_name
  end

  def updated_by_name
    updated_by.respond_to?(:full_name) ? updated_by.full_name : updated_by&.first_name
  end

  def self.add_cm_default_settings
    DEFAULT_SETTINGS.each do |setting|
      CmPlatformSetting.find_or_create_by(
        name: setting[:name],
        description: setting[:description],
        value: setting[:value],
        category: setting[:category] ? find_or_create_category(setting[:category]) : nil
      )
    end
  rescue => e
    Rails.logger.error "Failed to add default settings: #{e.message}"
  end

  def self.find_or_create_category(name)
    return nil unless ::Constant.respond_to?(:setting_category)

    ::Constant.setting_category.find_or_create_by(name: name)
  end

  def self.user_groups_enabled?
    setting = find_by(slug: "enable-user-groups")
    return false unless setting

    setting.value == true || %w[t true 1].include?(setting.value.to_s.downcase.strip)
  end

  def self.lexxy_templates
    lexxy_category = find_or_create_category("RichText Templates")
    return [] unless lexxy_category

    where(category_id: lexxy_category.id).map do |setting|
      {
        slug: setting.slug,
        name: setting.name,
        value: setting.value,
        description: setting.description
      }
    end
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

  def self.sync_project_settings_to_config
    PROJECT_SETTINGS_SLUG_MAP.each do |setting_slug, config_key|
      record = find_by(slug: setting_slug)
      next unless record&.value.present?

      Rails.application.config.x.project_settings.public_send(:"#{config_key}=", record.value)
    end
  rescue => e
    Rails.logger.error "Failed to sync project settings to config: #{e.message}"
  end

  private

  def sync_project_setting_to_config
    config_key = PROJECT_SETTINGS_SLUG_MAP[slug]
    return unless config_key

    Rails.application.config.x.project_settings.public_send(:"#{config_key}=", value.presence)
  end
end
