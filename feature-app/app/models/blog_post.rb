class BlogPost < ApplicationRecord
  has_paper_trail

  include Catalyst::Admin::BlogPost

  has_one_attached :featured_image
  has_rich_text :content

  enum :status, {draft: 0, published: 1, archived: 2}

  belongs_to :user
  belongs_to :blog_category

  validates :title, presence: true, uniqueness: {case_sensitive: false}

  before_validation :set_user

  after_commit :update_slug
  after_save :ensure_single_featured_post

  delegate :name, to: :blog_category, prefix: true, allow_nil: true

  scope :featured_filter, lambda { |featured, condition = nil|
    return nil if featured.nil? && condition.blank?

    ct_dropdown_filter_condition(column: :is_featured, value: featured, condition:)
  }

  def publish(published_at: Time.current)
    update!(status: :published, published_at: published_at)
    return unless is_featured

    mark_all_others_as_not_featured
  end

  def archive
    update!(status: :archived, archived_at: Time.current)
  end

  def move_to_draft
    update!(status: :draft, archived_at: nil)
  end

  private

  def ensure_single_featured_post
    return unless is_featured && saved_change_to_is_featured? && published?

    mark_all_others_as_not_featured
  end

  def mark_all_others_as_not_featured
    BlogPost.published.where.not(id: id).update_all(is_featured: false)
  end

  def update_slug
    return unless saved_change_to_title?

    self.slug = title.parameterize
    save!
  end

  def set_user
    return if user.present?

    self.user = Current.user
  end
end
