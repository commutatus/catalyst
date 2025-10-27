class CmRole < ApplicationRecord
  include CmAdmin::CmRole

  has_many :cm_permissions

  validates :name, uniqueness: true, presence: true
  validate :valid_default_redirect_path

  has_paper_trail

  def update_permissions(permission_params)
    saved = {}
    cm_permissions.group_by(&:ar_model_name).each do |model_name, permissions|
      saved[model_name] ||= {}
      permissions.each do |permission|
        saved[model_name][permission.action_name] = permission.scope_name
      end
    end

    changes = []
    deleted = {}
    permission_params.each do |model_name, action_arr|
      action_arr.each do |action_name, selected_option|
        permission_selected = selected_option.has_key?('is_checked')
        scope_name = selected_option['scope_name']

        next if saved[model_name].nil? && !permission_selected

        # new model introduced or previously unselected permission or scope change and the permission is selected
        if (saved[model_name].nil? || saved[model_name][action_name].nil? || saved[model_name][action_name] != scope_name) && permission_selected
          # If scope changed, delete the old permission first
          if saved[model_name].present? && saved[model_name][action_name].present? && saved[model_name][action_name] != scope_name
            deleted[model_name] ||= []
            deleted[model_name] << action_name
            if action_name == 'new'
              deleted[model_name] << 'create'
            elsif action_name == 'edit'
              deleted[model_name] << 'update'
            end
          end

          changes << { cm_role_id: id, ar_model_name: model_name, action_name:, scope_name: }
          if action_name == 'new'
            changes << { cm_role_id: id, ar_model_name: model_name, action_name: 'create', scope_name: }
          elsif action_name == 'edit'
            changes << { cm_role_id: id, ar_model_name: model_name, action_name: 'update', scope_name: }
          end
        elsif saved[model_name][action_name].present? && !permission_selected
          deleted[model_name] ||= []
          deleted[model_name] << action_name
          if action_name == 'new'
            deleted[model_name] << 'create'
          elsif action_name == 'edit'
            deleted[model_name] << 'update'
          end
        end
      end
    end

    deleted.each do |model_name, action_arr|
      cm_permissions.where(ar_model_name: model_name, action_name: action_arr).delete_all
    end

    CmPermission.insert_all(changes, record_timestamps: true) if changes.present?
  end

  private

  def valid_default_redirect_path
    return if default_redirect_path.blank?

    begin
      Rails.application.routes.recognize_path(default_redirect_path)
    rescue ActionController::RoutingError
      errors.add(:default_redirect_path, 'should be valid rails path')
    end
  end
end
