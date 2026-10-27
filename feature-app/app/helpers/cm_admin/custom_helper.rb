module CmAdmin
  module CustomHelper
    def select_options_for_cm_role(_ = nil, _ = nil)
      ::CmRole.pluck(:name, :id)
    end

    def select_options_for_user(_ = nil, _ = nil)
      ::User.all.map { |user| [user.full_name, user.id] }
    end

    def select_options_for_leave_type(_ = nil, _ = nil)
      ::LeaveType.order(:name).pluck(:name, :id)
    end

    def select_options_for_active_leave_type(_ = nil, _ = nil)
      ::LeaveType.active.order(:name).pluck(:name, :id)
    end

    def all_constant_types_option(_ = nil, _ = nil)
      ::CONSTANT_TYPES.map { |constant_type| [constant_type.to_s.titleize, constant_type] }
    end

    def select_options_for_constant_parent(_ = nil, _ = nil)
      ::Constant.pluck(:name, :id)
    end

    ::CONSTANT_TYPES.each do |constant_type|
      define_method :"select_options_for_#{constant_type}" do |_ = nil, _ = nil|
        ::Constant.send(constant_type).order(:position, :name).map { |c| [c.name, c.id] }
      end
    end

    def select_options_for_demo_form_status(_ = nil, _ = nil)
      ::DemoForm.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_user_form_status(_ = nil, _ = nil)
      ::UserForm.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_demo_form_default_status(_ = nil, _ = nil)
      ::DemoFormDefault.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_demo_form_default_filter_with_status(_ = nil, _ = nil)
      ::DemoFormDefaultFilterWith.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_is_active(_ = nil, _ = nil)
      [%w[Active true], %w[Inactive false]]
    end

    def select_options_for_preference(_ = nil, _ = nil)
      [
        ["Option 1", "option_1"],
        ["Option 2", "option_2"],
        ["Option 3", "option_3"]
      ]
    end
  end
end
