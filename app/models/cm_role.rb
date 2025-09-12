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

    created = []
    updated = []
    deleted = []
    permission_params.each do |model_name, action_arr|
      action_arr.each do |action_name, selected_option|
        checked = selected_option.has_key?('is_checked')
        scope_name = selected_option['scope_name']

        next if saved[model_name].nil? && !checked

        if saved[model_name].nil? || (saved[model_name][action_name].nil? && checked)
          created << { ar_model_name: model_name, action_name:, scope_name: }
        elsif saved[model_name][action_name].present? && !checked
          deleted << { ar_model_name: model_name, action_name: }
        elsif saved[model_name][action_name] != scope_name && checked
          updated << { ar_model_name: model_name, action_name:, scope_name: }
        end
      end
    end

    deleted.each do |permission|
      cm_permissions.where(ar_model_name: permission[:ar_model_name], action_name: permission[:action_name]).destroy_all
    end

    created.each do |permission|
      cm_permissions.create(ar_model_name: permission[:ar_model_name], action_name: permission[:action_name], scope_name: permission[:scope_name])
    end

    updated.each do |permission|
      cm_permissions.where(ar_model_name: permission[:ar_model_name],
                           action_name: permission[:action_name]).update(scope_name: permission[:scope_name])
    end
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
