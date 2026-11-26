FactoryBot.define do
  factory :cm_role, class: "Catalyst::Role" do
    name { Faker::Name.name }

    trait :with_full_permissions do
      after(:create) do |cm_role|
        models = %w[DemoForm User DemoFormDefault UserForm DemoFormFilterWith DemoFormDefaultFilterWith Catalyst::Role Constant Catalyst::FileExport
          LeaveRequest LeaveType Holiday EmployeeLeaveBalance CompensatoryLeaveCredit BlogPost BlogCategory Job JobApplication]
        permission_params = models.each_with_object({}) do |model, params|
          cm_model = Catalyst::Model.find_by(name: model)
          next if cm_model.blank?

          actions = cm_model.available_actions.map(&:name) - %w[create update]
          params[model] = actions.index_with { {"is_checked" => "1", "scope_name" => "all"} }
        end
        cm_role.update_permissions(permission_params)
        cm_role.cm_permissions.reset
      end
    end
  end
end
