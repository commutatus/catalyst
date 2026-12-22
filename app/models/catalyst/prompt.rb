class Catalyst::Prompt < ApplicationRecord
  self.table_name = "ct_prompts"

  has_paper_trail

  include Catalyst::Admin::Prompt
  include Trackable

  has_rich_text :prompt

  has_many :categories, as: :mappable, dependent: :destroy, class_name: "ConstantMap"
  has_many :constants, through: :categories

  validates :name, :slug, presence: true, uniqueness: {case_sensitive: false}

  before_validation :normalize_slug
  after_save :create_category_associations

  scope :with_category, lambda { |category_name|
    category = ::Constant.ct_prompt_category.find_by(name: category_name)
    return none unless category.present?

    joins(:categories)
      .joins(:constants)
      .where(categories: {constant: category})
      .distinct
  }

  scope :category_filter, lambda { |constant_ids, condition = nil|
    categorised = ConstantMap.where(mappable_type: polymorphic_name).select(:mappable_id)
    in_categories = categorised.where(constant_id: constant_ids)

    case condition.to_s
    when "is_not" then where.not(id: in_categories)
    when "is_empty" then where.not(id: categorised)
    when "is_not_empty" then where(id: categorised)
    else where(id: in_categories)
    end
  }

  # Handle dynamic scope methods for ct_prompt_category filtering (e.g., estimation_only)
  def self.method_missing(method_name, *args, &)
    if method_name.to_s.end_with?("_only")
      category_name = method_name.to_s.gsub("_only", "").titleize
      with_category(category_name)
    else
      super
    end
  end

  def self.respond_to_missing?(method_name, include_private = false)
    method_name.to_s.end_with?("_only") || super
  end

  def category_names
    constants.ct_prompt_category.order(:name).map(&:name).join(", ")
  end

  def category_ids
    categories.pluck(:constant_id)
  end

  def category_ids=(ids)
    @category_ids = Array(ids).reject(&:blank?)
  end

  private

  def normalize_slug
    self.slug = (slug.presence || name).to_s.parameterize if slug.blank? || slug_changed?
  end

  def create_category_associations
    return if @category_ids.blank?

    categories.destroy_all
    @category_ids.each do |category_id|
      categories.create(constant_id: category_id)
    end
  end
end
