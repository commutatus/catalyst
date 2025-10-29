module CmAdmin
  module CustomHelper
    def select_options_for_cm_role(_ = nil, _ = nil)
      ::CmRole.pluck(:name, :id)
    end

    def select_options_for_user(_ = nil, _ = nil)
      ::User.all.map { |user| [user.full_name, user.id] }
    end

    def all_constant_types_option(_ = nil, _ = nil)
      ::Constant::CONSTANT_TYPES.map { |constant_type| [constant_type.to_s.titleize, constant_type] }
    end

    def select_options_for_constant_parent(_ = nil, _ = nil)
      ::Constant.pluck(:name, :id)
    end

    ::Constant::CONSTANT_TYPES.each do |constant_type|
      define_method("select_options_for_#{constant_type}") do |_, _|
        ::Constant.send(constant_type).order(name: :asc).all.map { |c| [c.name, c.id] }
      end
    end

    def select_options_for_demo_form_status(_ = nil, _ = nil)
      ::DemoForm.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_preference(_ = nil, _ = nil)
      [
        ['Option 1', 'option_1'],
        ['Option 2', 'option_2'],
        ['Option 3', 'option_3']
      ]
    end

    def select_options_for_setting_category(_ = nil, _ = nil)
      ::Constant.setting_category.map { |category| [category.name, category.id] }
    end
  end
end
