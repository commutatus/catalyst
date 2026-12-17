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

  describe "a member import" do
    let(:other_record) { FactoryBot.create(:demo_form) }
    let(:user) { FactoryBot.create(:user, ct_role: FactoryBot.create(:ct_role)) }
    let(:import_action) do
      Catalyst::Models::Action.new(name: "import", verb: :get, path: ":id/import", action_type: :default,
        model_name: "DemoForm", route_type: :member)
    end

    before do
      in_scope = DemoForm.where(id: record.id)
      stub_const("Catalyst::DemoFormPolicyImportScope", Class.new(ApplicationPolicy::Scope) { define_method(:resolve) { in_scope } })
      allow(Catalyst::Authorization).to receive(:allowed?).and_return(true)
      model.available_actions << import_action
    end

    after { model.available_actions.delete(import_action) }

    def import(params)
      authorize(Catalyst::Actions::Import, params)
    rescue ActiveRecord::RecordInvalid => error
      # These params have no file, so an authorised import stops at the file import's own validations.
      error.record
    end

    it "denies a request without a record id" do
      [Catalyst::Actions::Import, Catalyst::Actions::ImportForm].each do |service_class|
        expect { authorize(service_class, ct_file_import: {associated_model_id: ""}) }
          .to raise_error(Pundit::NotAuthorizedError, /needs the record/)
      end
    end

    it "checks the record in the URL when the submitted id is blank" do
      expect { import(id: other_record.id, ct_file_import: {associated_model_id: ""}) }
        .to raise_error(Pundit::NotAuthorizedError, Catalyst::Authorization::OUT_OF_SCOPE_MESSAGE)
    end

    it "imports into the record in the URL, not the submitted one" do
      allow(Catalyst::FileImport).to receive(:new).and_wrap_original do |original, *args|
        original.call(*args).tap { |file_import| allow(file_import).to receive(:save!) { raise ActiveRecord::RecordInvalid, file_import } }
      end

      [{associated_model_id: ""}, {associated_model_id: other_record.id}].each do |submitted|
        expect(import(id: record.id, ct_file_import: submitted).associated_model_id).to eq(record.id)
      end
    end
  end
end
