module CustomFilterScopes
  extend ActiveSupport::Concern

  included do
    scope :custom_search, lambda { |query|
      where('name ILIKE ?', "%#{query}%")
    }

    # filter_with scopes receive (value, condition) since v8.2.0; see the v8.2.0 upgrade guide
    scope :custom_status_filter, lambda { |statuses, condition = nil|
      ct_dropdown_filter_condition(column: :status, value: statuses, condition:)
    }

    scope :custom_user_filter, lambda { |user_id, condition = nil|
      ct_dropdown_filter_condition(column: :user_id, value: user_id, condition:)
    }

    scope :custom_email_filter, lambda { |value, condition = nil|
      ct_string_filter_condition(column: :email, value:, condition:)
    }

    scope :custom_age_range, lambda { |value, condition = nil|
      ct_range_filter_condition(column: :age, value:, condition:)
    }

    scope :custom_is_active_filter, lambda { |value, condition = nil|
      ct_dropdown_filter_condition(column: :is_active, value:, condition:)
    }

    scope :custom_created_at_range, lambda { |value, condition = nil|
      ct_range_filter_condition(column: :created_at, value:, condition:)
    }

    scope :sort_by_age_nulls_first, lambda { |direction|
      direction = %w[asc desc].include?(direction&.downcase) ? direction.upcase : 'ASC'
      order(Arel.sql("age #{direction} NULLS FIRST"))
    }

    scope :sort_by_name_case_insensitive, lambda { |direction|
      direction = %w[asc desc].include?(direction&.downcase) ? direction.upcase : 'ASC'
      order(Arel.sql("LOWER(name) #{direction} NULLS LAST"))
    }

    scope :sort_by_user_full_name, lambda { |direction|
      direction = %w[asc desc].include?(direction&.downcase) ? direction.upcase : 'ASC'
      joins(:user).order(Arel.sql("LOWER(users.first_name) #{direction}, LOWER(users.last_name) #{direction} NULLS LAST"))
    }

    scope :sort_by_status_custom, lambda { |direction|
      direction = %w[asc desc].include?(direction&.downcase) ? direction.upcase : 'ASC'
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
