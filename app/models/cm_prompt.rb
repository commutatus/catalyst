class CmPrompt < ApplicationRecord
  has_paper_trail

  include CmAdmin::CmPrompt
  include Trackable

  has_rich_text :prompt

  has_many :categories, as: :mappable, dependent: :destroy, class_name: 'ConstantMap'
  has_many :constants, through: :categories

  validates :name, :slug, presence: true, uniqueness: { case_sensitive: false }

  before_validation :set_slug_from_name
  after_save :create_category_associations

  scope :with_category, lambda { |category_name|
    category = ::Constant.cm_prompt_category.find_by(name: category_name)
    return none unless category.present?

    joins(:categories)
      .joins(:constants)
      .where(categories: { constant: category })
      .distinct
  }

  # Handle dynamic scope methods for cm_prompt_category filtering (e.g., estimation_only)
  def self.method_missing(method_name, *args, &)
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
    constants.cm_prompt_category.order(:name).map(&:name).join(', ')
  end

  def category_ids
    categories.pluck(:constant_id)
  end

  def category_ids=(ids)
    @category_ids = Array(ids).reject(&:blank?)
  end

  private

  def set_slug_from_name
    self.slug = name&.parameterize if slug.blank?
  end

  def create_category_associations
    return if @category_ids.blank?

    categories.destroy_all
    @category_ids.each do |category_id|
      categories.create(constant_id: category_id)
    end
  end
end
