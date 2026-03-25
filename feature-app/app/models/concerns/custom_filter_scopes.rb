module CustomFilterScopes
  extend ActiveSupport::Concern

  included do
    scope :custom_search, lambda { |query|
      where('name ILIKE ?', "%#{query}%")
    }

    scope :custom_status_filter, lambda { |statuses|
      where(status: statuses)
    }

    scope :custom_user_filter, lambda { |user_id|
      where(user_id: user_id)
    }

    scope :custom_age_range, lambda { |from, to|
      if from.present? && to.present?
        where('age BETWEEN ? AND ?', from.to_i, to.to_i)
      elsif from.present?
        where('age >= ?', from.to_i)
      else
        to.present? ? where('age <= ?', to.to_i) : all
      end
    }

    scope :custom_is_active_filter, lambda { |value|
      where(is_active: value)
    }

    scope :custom_created_at_range, lambda { |from, to|
      if from.present? && to.present?
        where(created_at: from..to)
      elsif from.present?
        where('created_at >= ?', from)
      else
        to.present? ? where('created_at <= ?', to) : all
      end
    }
  end
end
