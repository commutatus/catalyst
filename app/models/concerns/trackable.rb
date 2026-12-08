module Trackable
  extend ActiveSupport::Concern

  included do
    belongs_to :created_by, class_name: Catalyst.config.user_class.to_s, optional: true
    belongs_to :updated_by, class_name: Catalyst.config.user_class.to_s, optional: true

    after_create :set_created_by, :set_updated_by
    after_update :set_updated_by

    delegate :full_name, :email, to: :created_by, prefix: true, allow_nil: true
    delegate :full_name, :email, to: :updated_by, prefix: true, allow_nil: true

    private

    def set_created_by
      update_trackable_column(:created_by_id)
    end

    def set_updated_by
      update_trackable_column(:updated_by_id)
    end

    def update_trackable_column(column)
      if has_attribute?(column)
        update_column(column, Current.user&.id) if Current.user.present?
      else
        return if Rails.env.production?

        raise StandardError, "#{column} column is missing. Run `rails g catalyst:add_trackable_columns`"
      end
    end
  end
end
