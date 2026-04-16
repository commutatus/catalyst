class DemoForm < ApplicationRecord
  has_paper_trail

  include CmAdmin::DemoForm

  has_rich_text :content

  has_one_attached :image
  has_many_attached :documents

  enum :status, { draft: 0, published: 1, rejected: 2, archived: 3 }

  belongs_to :user
  belongs_to :currency, class_name: 'Constant', optional: true

  has_many :constant_maps, as: :mappable, dependent: :destroy
  has_many :constants, through: :constant_maps

  validates :name, :age, presence: true
  validates :form_url, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]), message: 'must be a valid URL' }, allow_blank: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  delegate :name, to: :currency, prefix: true, allow_nil: true
  delegate :full_name, to: :user, prefix: true, allow_nil: true

  def tag_names
    Constant.where(id: tag_ids).order(:id).map(&:name).join(', ')
  end

  def category_names
    Constant.where(id: category_ids).order(:id).map(&:name).join(', ')
  end

  scope :age_range, lambda { |from, to|
    if from.present? && to.present?
      where('age BETWEEN ? AND ?', from.to_i, to.to_i)
    elsif from.present?
      where('age >= ?', from.to_i)
    else
      to.present? ? where('age <= ?', to.to_i) : all
    end
  }

  scope :age_range, lambda { |from, to|
    if from.present? && to.present?
      where('age BETWEEN ? AND ?', from.to_i, to.to_i)
    elsif from.present?
      where('age >= ?', from.to_i)
    else
      to.present? ? where('age <= ?', to.to_i) : all
    end
  }
end
