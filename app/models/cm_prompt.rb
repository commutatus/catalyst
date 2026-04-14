class CmPrompt < ApplicationRecord
  has_paper_trail

  include CmAdmin::CmPrompt
  include Trackable

  has_rich_text :prompt

  has_many :constant_maps, as: :mappable, dependent: :destroy
  has_many :constants, through: :constant_maps

  validates :name, :slug, presence: true, uniqueness: { case_sensitive: false }

  before_validation :set_slug_from_name
  after_save :create_category_associations

  scope :with_category, lambda { |category_name|
    category = ::Constant.prompt_category.find_by(name: category_name)
    return none unless category.present?

    joins(:constant_maps)
      .joins(:constants)
      .where(constant_maps: { constant: category })
      .distinct
  }

  # Handle dynamic scope methods for prompt_category filtering (e.g., estimation_only)
  def self.method_missing(method_name, *args, &block)
    if method_name.to_s.end_with?('_only')
      category_name = method_name.to_s.gsub('_only', '').titleize
      with_category(category_name)
    else
      super
    end
  end

  def self.respond_to_missing?(method_name, include_private = false)
    method_name.to_s.end_with?('_only') || super
  end

  def category_names
    constants.prompt_category.order(:name).map(&:name).join(', ')
  end

  def category_ids
    constant_maps.joins(:constant)
                 .merge(::Constant.prompt_category)
                 .pluck(:constant_id)
  end

  def category_ids=(ids)
    @category_ids = Array(ids).reject(&:blank?)
  end

  private

  def set_slug_from_name
    self.slug = name&.parameterize if slug.blank?
  end

  def create_category_associations
    return unless @category_ids.present?

    prompt_category_constants = ::Constant.prompt_category.where(id: @category_ids)
    prompt_category_constants.each do |constant|
      constant_maps.find_or_create_by(constant: constant)
    end
    @category_ids = nil
  end
end
