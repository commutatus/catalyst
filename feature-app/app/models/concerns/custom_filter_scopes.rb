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

    scope :sort_by_age_nulls_first, lambda { |direction|
      direction = ['asc', 'desc'].include?(direction&.downcase) ? direction.upcase : 'ASC'
      order(Arel.sql("age #{direction} NULLS FIRST"))
    }

    scope :sort_by_name_case_insensitive, lambda { |direction|
      direction = ['asc', 'desc'].include?(direction&.downcase) ? direction.upcase : 'ASC'
      order(Arel.sql("LOWER(name) #{direction} NULLS LAST"))
    }

    scope :sort_by_user_full_name, lambda { |direction|
      direction = ['asc', 'desc'].include?(direction&.downcase) ? direction.upcase : 'ASC'
      joins(:user).order(Arel.sql("LOWER(users.first_name) #{direction}, LOWER(users.last_name) #{direction} NULLS LAST"))
    }

    scope :sort_by_status_custom, lambda { |direction|
      direction = ['asc', 'desc'].include?(direction&.downcase) ? direction.upcase : 'ASC'
      order(Arel.sql("CASE status 
                      WHEN 1 THEN 1  -- published
                      WHEN 0 THEN 2  -- draft
                      WHEN 2 THEN 3  -- rejected
                      WHEN 3 THEN 4  -- archived
                      ELSE 5
                     END #{direction} NULLS LAST"))
    }
  end
end
