FactoryBot.define do
  factory :cm_role do
    name { Faker::Name.name }

    trait :with_full_permissions do
      after(:create) do |cm_role|
        models = %w[DemoForm User DemoFormDefault UserForm DemoFormFilterWith DemoFormDefaultFilterWith CmRole Constant CtFileExport]
        models.each do |model|
          cm_model = CmAdmin::Model.find_by(name: model)
          next if cm_model.blank?

          available_actions = cm_model.available_actions.map(&:name)
          available_actions.each do |action|
            cm_role.cm_permissions.create(action_name: action, ar_model_name: model, scope_name: 'all')
          end
        end
      end
    end
  end
end
