FactoryBot.define do
  factory :ct_role, class: "Catalyst::Role" do
    name { Faker::Name.name }

    trait :with_full_permissions do
      after(:create) do |ct_role|
        models = %w[DemoForm User DemoFormDefault UserForm DemoFormFilterWith DemoFormDefaultFilterWith Catalyst::Role Constant Catalyst::FileExport
          LeaveRequest LeaveType Holiday EmployeeLeaveBalance CompensatoryLeaveCredit BlogPost BlogCategory Job JobApplication Project Task Profile]
        permission_params = models.each_with_object({}) do |model, params|
          ct_model = Catalyst::Model.find_by(name: model)
          next if ct_model.blank?

          actions = ct_model.available_actions.map(&:name) - %w[create update]
          params[model] = actions.index_with { {"is_checked" => "1", "scope_name" => "all"} }
        end
        ct_role.update_permissions(permission_params)
        ct_role.ct_permissions.reset
      end
    end
  end
end
