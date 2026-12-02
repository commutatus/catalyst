module Catalyst
  module UserGroupHelper
    def select_options_for_ct_user_groups(_ = nil, _ = nil)
      ::Catalyst::UserGroup.order(:name).pluck(:name, :id)
    end

    def select_options_for_ct_roles(record_or_field = nil, value_or_name = nil)
      roles = ::Catalyst::Role.order(:name)
      return roles.pluck(:name, :id) unless ::Catalyst::PlatformSetting.user_groups_enabled?

      group_name = if record_or_field.is_a?(String) || record_or_field.is_a?(Symbol)
        value_or_name
      else
        record_or_field.try(:user_group)
      end

      if group_name.present?
        group = ::Catalyst::UserGroup.find_by(name: group_name.to_s.titleize) || ::Catalyst::UserGroup.find_by(name: group_name)
        roles = group ? group.ct_roles.order(:name) : ::Catalyst::Role.none
      end
      roles.pluck(:name, :id)
    end
  end
end
