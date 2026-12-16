require "rails_helper"

RSpec.describe "Import authorization for a host model" do
  let(:user) { FactoryBot.create(:user) }
  let(:model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:controller) { Catalyst::DemoFormController.new.tap { |instance| instance.instance_variable_set(:@model, model) } }
  let(:record) { FactoryBot.create(:demo_form) }

  before { allow(Current).to receive(:user).and_return(user) }

  def authorize(service_class, params)
    service_class.new(action: nil, ar_model: DemoForm, params: ActionController::Parameters.new(params), controller:).call
  end

  [Catalyst::Actions::Import, Catalyst::Actions::ImportForm].each do |service_class|
    it "#{service_class} denies a user without the import permission" do
      expect { authorize(service_class, {}) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "#{service_class} denies a record outside the import permission's scope" do
      stub_const("Catalyst::DemoFormPolicyImportScope", Class.new(ApplicationPolicy::Scope) { def resolve = scope.none })
      allow(Catalyst::Authorization).to receive(:allowed?).and_return(true)

      expect { authorize(service_class, ct_file_import: {associated_model_id: record.id}, associated_model_id: record.id) }
        .to raise_error(Pundit::NotAuthorizedError, Catalyst::Authorization::OUT_OF_SCOPE_MESSAGE)
    end
  end
end
