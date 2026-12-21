module CustomFilterScopes
  extend ActiveSupport::Concern

  class_methods do
    def ordered_by(node, direction)
      (direction.to_s.downcase == "desc") ? node.desc : node.asc
    end
  end

  included do
    scope :custom_search, lambda { |query|
      where("name ILIKE ?", "%#{query}%")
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
      order(ordered_by(arel_table[:age], direction).nulls_first)
    }

    scope :sort_by_name_case_insensitive, lambda { |direction|
      order(ordered_by(arel_table[:name].lower, direction).nulls_last)
    }

    scope :sort_by_user_full_name, lambda { |direction|
      users = User.arel_table
      joins(:user).order(ordered_by(users[:first_name].lower, direction), ordered_by(users[:last_name].lower, direction).nulls_last)
    }

    scope :sort_by_status_custom, lambda { |direction|
      status_rank = Arel::Nodes::Case.new(arel_table[:status])
        .when(statuses[:published]).then(1)
        .when(statuses[:draft]).then(2)
        .when(statuses[:rejected]).then(3)
        .when(statuses[:archived]).then(4)
        .else(5)
      order(ordered_by(status_rank, direction).nulls_last)
    }
  end
end
