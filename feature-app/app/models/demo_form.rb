class DemoForm < ApplicationRecord
  has_paper_trail

  include CmAdmin::DemoForm

  has_rich_text :content

  has_one_attached :image
  has_many_attached :documents

  # Virtual field used by the bulk_upload_media custom action form.
  attr_accessor :attachments

  enum :status, {draft: 0, published: 1, rejected: 2, archived: 3}

  belongs_to :user
  belongs_to :currency, class_name: "Constant", optional: true

  has_many :constant_maps, as: :mappable, dependent: :destroy
  has_many :constants, through: :constant_maps
  accepts_nested_attributes_for :constant_maps, allow_destroy: true

  has_many :sub_forms, -> { order(position: :asc) }, dependent: :destroy
  accepts_nested_attributes_for :sub_forms, allow_destroy: true
  accepts_nested_attributes_for :constant_maps, allow_destroy: true

  validates :name, :age, presence: true
  validates :form_url, format: {with: URI::DEFAULT_PARSER.make_regexp(%w[http https]), message: "must be a valid URL"}, allow_blank: true
  validates :email, format: {with: URI::MailTo::EMAIL_REGEXP}, allow_blank: true
  validate :publish_only_from_draft, if: :will_save_change_to_status?

  monetize :budget_cents, allow_nil: true

  delegate :name, to: :currency, prefix: true, allow_nil: true
  delegate :full_name, to: :user, prefix: true, allow_nil: true

  def tag_names
    Constant.where(id: tag_ids).order(:id).map(&:name).join(", ")
  end

  def category_names
    Constant.where(id: category_ids).order(:id).map(&:name).join(", ")
  end

  scope :age_range, lambda { |from, to|
    if from.present? && to.present?
      where("age BETWEEN ? AND ?", from.to_i, to.to_i)
    elsif from.present?
      where("age >= ?", from.to_i)
    else
      to.present? ? where("age <= ?", to.to_i) : all
    end
  }

  private

  def publish_only_from_draft
    from, to = status_change_to_be_saved
    return unless to == "published" && %w[rejected archived].include?(from)

    errors.add(:status, "can publish only from draft status")
  end
end
