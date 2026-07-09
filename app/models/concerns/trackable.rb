module Trackable
  extend ActiveSupport::Concern

  included do
    belongs_to :created_by, class_name: 'User', optional: true
    belongs_to :updated_by, class_name: 'User', optional: true

    after_create :set_created_by, :set_updated_by
    after_update :set_updated_by

    delegate :full_name, :email, to: :created_by, prefix: true, allow_nil: true
    delegate :full_name, :email, to: :updated_by, prefix: true, allow_nil: true

    private

    def set_created_by
      raise StandardError, "created_by_id column is missing. Run `rails g cm_admin:add_trackable_columns`" unless has_attribute?(:created_by_id)

      update_column(:created_by_id, Current.user&.id) if Current.user.present?
    end

    def set_updated_by
      raise StandardError, "updated_by_id column is missing. Run `rails g cm_admin:add_trackable_columns`" unless has_attribute?(:updated_by_id)

      update_column(:updated_by_id, Current.user&.id) if Current.user.present?
    end
  end
end
