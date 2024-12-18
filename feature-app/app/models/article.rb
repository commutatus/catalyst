class Article < ApplicationRecord
  include CmAdmin::Article
  has_one_attached :image
  has_many_attached :docs

  validates :title, presence: true
  validates :content, presence: true
  validates :published_at, presence: true
  validates :published, inclusion: { in: [true, false] }
  validates :readed, inclusion: { in: ['yes', 'no'] }
  validates :reviewed, inclusion: { in: [true, false] }

  enum :category, { news: 0, blog: 1, tutorial: 2, review: 3 }
  enum :tags, { technology: 0, science: 1, social: 2, ai: 3, movie: 4, drama: 5 }
end