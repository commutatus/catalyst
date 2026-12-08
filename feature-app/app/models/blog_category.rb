class BlogCategory < ApplicationRecord
  has_paper_trail

  include Catalyst::Admin::BlogCategory

  validates :name, presence: true

  belongs_to :color, class_name: "Constant", optional: true
  has_many :blog_posts, dependent: :nullify

  after_commit :set_slug

  delegate :name, to: :color, prefix: true, allow_nil: true

  private

  def set_slug
    return unless saved_change_to_name? || slug.blank?

    slugged = name.parameterize
    slugged += "-#{id}" if BlogCategory.where(slug: slugged).where.not(id: id).exists?

    update_column(:slug, slugged)
  end
end
