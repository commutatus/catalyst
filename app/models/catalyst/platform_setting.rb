class Catalyst::PlatformSetting < ApplicationRecord
  self.table_name = "ct_platform_settings"

  has_paper_trail

  UPLOAD_FILE_TYPES = %i[single_file_upload multi_file_upload].freeze

  DEFAULT_SETTINGS = [
    {name: "Login Layout", description: "The layout style for login pages (Background Image or Split Screen).",
     value: "background_image", category: "Login Page", input_type: :single_select,
     collection: %w[background_image split_screen]},
    {name: "Login Image", description: "The background or side image for login pages.",
     category: "Login Page", input_type: :single_file_upload},
    {name: "Lexxy Template", description: "The default Lexxy template.",
     category: "RichText Templates"},
    {name: "Catalyst AI Greeting", description: "The greeting message shown at the start of every Catalyst AI chat.",
     value: "Hi! How can I help you today?", category: "Catalyst AI"},
    {name: "Catalyst AI Endpoint", category: "Catalyst AI",
     description: "The base URL of an OpenAI-compatible API to use for Catalyst AI replies instead of OpenRouter " \
       "(e.g. https://llm.example.com/v1). The CATALYST_AI_API_KEY key is sent to it. Leave blank to use OpenRouter."},
    {name: "Catalyst AI Model", category: "Catalyst AI",
     description: "The model ID used by Catalyst AI: an OpenRouter ID (e.g. openai/gpt-5.6), or the name used by the " \
       "Catalyst AI Endpoint. Leave blank for the default OpenRouter model."},
    {name: "Catalyst AI Queue", description: "The Sidekiq queue used to process Catalyst AI replies.",
     value: "default", category: "Catalyst AI"},
    {name: "Catalyst AI Transcription Endpoint", category: "Catalyst AI",
     description: "The base URL of an OpenAI-compatible API to use for voice input instead of OpenRouter " \
       "(e.g. https://speech.example.com/v1). The CATALYST_AI_TRANSCRIPTION_API_KEY key is sent to it. Leave blank to use OpenRouter."},
    {name: "Catalyst AI Transcription Model", category: "Catalyst AI",
     description: "The model ID used by Catalyst AI for voice input: an OpenRouter ID (e.g. openai/gpt-transcribe), or the name " \
       "used by the Catalyst AI Transcription Endpoint. Leave blank for the default OpenRouter model."},
    {name: "Enable User Groups",
     description: "When on, roles can be mapped to user groups and role dropdowns filter by the selected user group. " \
       "Create the user groups and map roles first — dropdowns are empty for a user group that has no roles or doesn't exist.",
     value: false, input_type: :switch}
  ].freeze

  include Catalyst::Admin::PlatformSetting

  has_one_attached :file

  validates :name, :slug, presence: true, uniqueness: {case_sensitive: false}
  validates :value, format: {with: %r{\Ahttps?://[^\s/?#]+[^\s?#]*\z}i, message: "must be a URL starting with http:// or https://"},
    allow_blank: true, if: -> { Catalyst::AiEndpoint::SETTING_SLUGS.include?(slug) }

  belongs_to :category, class_name: "Constant", optional: true
  belongs_to :created_by, polymorphic: true, optional: true
  belongs_to :updated_by, polymorphic: true, optional: true

  before_validation :update_slug
  after_create :set_created_by, :set_updated_by
  after_update :set_updated_by
  after_commit :bust_platform_settings_cache
  delegate :name, to: :category, allow_nil: true, prefix: true

  def created_by_name
    created_by.respond_to?(:full_name) ? created_by.full_name : created_by&.first_name
  end

  def updated_by_name
    updated_by.respond_to?(:full_name) ? updated_by.full_name : updated_by&.first_name
  end

  def self.add_ct_default_settings
    DEFAULT_SETTINGS.each do |setting|
      Catalyst::PlatformSetting.find_or_create_by(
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
    previous_slug_count = ::Catalyst::PlatformSetting.where.not(id: id).where(slug: updated_slug).count
    updated_slug = "#{updated_slug}-#{previous_slug_count}" if previous_slug_count.positive?
    self.slug = updated_slug
  end

  def set_created_by
    update_columns(created_by_id: Current.user&.id, created_by_type: Current.user&.class&.name)
  end

  def set_updated_by
    update_columns(updated_by_id: Current.user&.id, updated_by_type: Current.user&.class&.name)
  end

  private

  def bust_platform_settings_cache
    Catalyst::PlatformSettings.bust_cache!(slug, slug_before_last_save)
  end
end
