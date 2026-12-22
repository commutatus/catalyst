require "rails_helper"

RSpec.describe "Params a form does not declare", type: :request do
  let(:user) { catalyst_sign_in }
  let(:other_user) { FactoryBot.create(:user) }

  before { user }

  def ct_model(model) = Catalyst::Model.find_by(name: model.name)

  # Form objects are built from the DSL, so a spec can give an action other fields than the feature app declares.
  def declare_form(model, action_name, &block)
    action = Catalyst::Models::Action.find_by(ct_model(model), name: action_name.to_s)
    section = Catalyst::Models::Section.new("Details", action, ct_model(model), nil, nil, nil, &block)
    fields = ct_model(model).available_fields.merge(action_name => [section])
    allow(ct_model(model)).to receive(:available_fields).and_return(fields)
    allow(action).to receive(:steps).and_return([])
  end

  def declare_dynamic_form(model, action_name, &block)
    action = Catalyst::Models::Action.find_by(ct_model(model), name: action_name.to_s)
    allow(action).to receive_messages(dynamic: true, form_block: block, steps: [])
  end

  def update(record, attributes, **params)
    patch catalyst_path(record.class, :update, record), params: {record.model_name.param_key => attributes, **params}
    record.reload
  end

  def create(model, attributes, query = {})
    path = [catalyst_path(model, :create), query.to_query.presence].compact.join("?")
    post path, params: {model.model_name.param_key => attributes}
  end

  describe "top-level columns" do
    it "are ignored on update, while declared fields save" do
      claim = FactoryBot.create(:expense_claim, :submitted, user:)

      update(claim, {title: "Taxi", amount: "45.50", status: "approved", user_id: other_user.id})

      expect(claim).to have_attributes(title: "Taxi", amount: 45.5, status: "submitted", user_id: user.id)
    end

    it "are ignored on create, while declared fields save" do
      create(ExpenseClaim, {title: "Taxi", amount: "45.50", status: "reimbursed", payment_state: "paid"})

      expect(ExpenseClaim.last).to have_attributes(title: "Taxi", amount: 45.5, status: "draft", payment_state: "unpaid")
    end

    it "save when additional_permitted_fields lists them" do
      allow(ct_model(ExpenseClaim)).to receive(:additional_permitted_fields).and_return([:user_id])
      claim = FactoryBot.create(:expense_claim, user:)

      update(claim, {user_id: other_user.id})

      expect(claim.user_id).to eq(other_user.id)
    end

    it "use the fields of the submitted form, not of the other one" do
      create(BlogCategory, {name: "News", slug: "chosen-slug"})

      expect(BlogCategory.find_by(name: "News").slug).not_to eq("chosen-slug")
    end

    it "are logged by name, without their values" do
      claim = FactoryBot.create(:expense_claim, user:)
      allow(Rails.logger).to receive(:warn)

      update(claim, {title: "Taxi", rejection_comment: "secret text"})

      expect(Rails.logger).to have_received(:warn).with(/ExpenseClaim edit form.*"rejection_comment"/).once
      expect(Rails.logger).not_to have_received(:warn).with(/secret text/)
    end

    it "do not raise when unpermitted parameters are set to raise" do
      claim = FactoryBot.create(:expense_claim, user:)
      original = ActionController::Parameters.action_on_unpermitted_parameters
      ActionController::Parameters.action_on_unpermitted_parameters = :raise

      update(claim, {title: "Taxi", status: "approved"})

      expect(claim).to have_attributes(title: "Taxi", status: "draft")
    ensure
      ActionController::Parameters.action_on_unpermitted_parameters = original
    end

    it "save stored attributes on a form that declares no fields, as before" do
      leave_request = FactoryBot.create(:leave_request, user:)
      allow(ct_model(LeaveRequest)).to receive(:available_fields).and_return(ct_model(LeaveRequest).available_fields.merge(edit: []))

      update(leave_request, {reason: "Family event", approved_by: user.id.to_s})

      expect(leave_request).to have_attributes(reason: "Family event", approved_by: user.id.to_s)
    end

    it "save on a form that declares no fields, as it shows every column" do
      allow(ct_model(Holiday)).to receive(:available_fields).and_return(ct_model(Holiday).available_fields.merge(new: []))

      create(Holiday, {name: "Founders' Day", date: "2026-08-03"})

      expect(Holiday.last).to have_attributes(name: "Founders' Day", date: Date.new(2026, 8, 3))
    end
  end

  describe "field types" do
    let(:demo_form) { FactoryBot.create(:demo_form, user:) }

    it "saves money fields declared by either name" do
      declare_form(DemoForm, :edit) { form_field :budget, input_type: :decimal }
      expect(update(demo_form, {budget: "12.50"}).budget_cents).to eq(1250)

      declare_form(DemoForm, :edit) { form_field :budget_cents, input_type: :integer }
      expect(update(demo_form, {budget_cents: "900"}).budget_cents).to eq(900)
    end

    it "ignores money columns the form does not declare" do
      declare_form(DemoForm, :edit) { form_field :name }

      expect { update(demo_form, {name: "Renamed", budget_cents: "900", budget: "9"}) }.not_to change { demo_form.reload.budget_cents }
      expect(demo_form.name).to eq("Renamed")
    end

    it "saves array columns, rich text and attachments" do
      tag = FactoryBot.create(:constant)
      image = fixture_file_upload(Rails.root.join("spec/support/fixtures").glob("*.{png,jpg}").first, "image/png")
      documents = Array.new(2) { |index| Rack::Test::UploadedFile.new(StringIO.new("doc"), "text/plain", original_filename: "#{index}.txt") }
      declare_form(DemoForm, :edit) do
        form_field :tag_ids, input_type: :multi_select
        form_field :content, input_type: :rich_text
        form_field :image, input_type: :single_file_upload
        form_field :documents, input_type: :multi_file_upload
      end

      update(demo_form, {tag_ids: ["", tag.id], content: "<p>Hello</p>", image:, documents:})

      expect(demo_form.tag_ids.compact.map(&:to_i)).to eq([tag.id])
      expect(demo_form.content.to_plain_text).to eq("Hello")
      expect(demo_form.image).to be_attached
      expect(demo_form.documents.count).to eq(2)
    end

    it "ignores attachments the form does not declare" do
      declare_form(DemoForm, :edit) { form_field :name }

      update(demo_form, {name: "Renamed", image: Rack::Test::UploadedFile.new(StringIO.new("x"), "image/png", original_filename: "x.png")})

      expect(demo_form.image).not_to be_attached
    end

    it "permits fields declared inside a section that renders a partial" do
      action = Catalyst::Models::Action.find_by(ct_model(DemoForm), name: "edit")
      section = Catalyst::Models::Section.new("Custom", action, ct_model(DemoForm), nil, nil, nil, "some/partial") { form_field :phone }
      definition = Catalyst::FormDefinition.new(DemoForm, [section], include_partials: true)
      raw = ActionController::Parameters.new(phone: "123", email: "a@example.com")

      permitted = Catalyst::FormParams.new(raw:, record: DemoForm.new, definition:, params: raw).permit

      expect(permitted.to_h).to eq("phone" => "123")
    end
  end

  describe "hidden and disabled fields" do
    it "are ignored" do
      leave_type = FactoryBot.create(:leave_type)

      update(leave_type, {name: "Casual", is_compensatory: "1", expiry_days: "30"})

      expect(leave_type).to have_attributes(name: "Casual", is_compensatory: false, expiry_days: nil)
    end

    it "save when another submitted value reveals them" do
      demo_form = FactoryBot.create(:demo_form, user:, is_active: false)
      declare_form(DemoForm, :edit) do
        form_field :is_active, input_type: :switch
        form_field :description, input_type: :text, display_if: lambda(&:is_active?)
      end

      expect(update(demo_form, {description: "Hidden"}).description).not_to eq("Hidden")
      expect(update(demo_form, {is_active: "1", description: "Shown"}).description).to eq("Shown")
    end

    it "are not revealed by a value the form does not let the user set" do
      demo_form = FactoryBot.create(:demo_form, user:, is_active: false)
      declare_form(DemoForm, :edit) do
        form_field :is_active, input_type: :switch, disabled: ->(_) { true }
        form_field :description, input_type: :text, display_if: lambda(&:is_active?)
      end

      update(demo_form, {is_active: "1", description: "Hidden"})

      expect(demo_form).to have_attributes(is_active: false)
      expect(demo_form.description).not_to eq("Hidden")
    end

    it "ignore the Referer header" do
      demo_form = FactoryBot.create(:demo_form, user:)
      declare_form(DemoForm, :edit) do
        form_field :description, input_type: :text, display_if: ->(_record, params) { params[:kind] == "long" }
      end

      patch catalyst_path(DemoForm, :update, demo_form), params: {demo_form: {description: "Long text"}},
        headers: {"HTTP_REFERER" => "http://www.example.com/catalyst/demo_forms/#{demo_form.id}/edit?kind=long"}

      expect(demo_form.reload.description).not_to eq("Long text")
    end

    it "judge disabled on the record before the submitted values" do
      demo_form = FactoryBot.create(:demo_form, user:, is_featured: true)
      declare_form(DemoForm, :edit) do
        form_field :is_featured, input_type: :check_box
        form_field :name, disabled: lambda(&:is_featured?)
      end

      update(demo_form, {is_featured: "0", name: "Unlocked"})

      expect(demo_form).to have_attributes(is_featured: false)
      expect(demo_form.name).not_to eq("Unlocked")
    end

    it "drop a field that a later value hides again" do
      demo_form = FactoryBot.create(:demo_form, user:, is_active: false, is_featured: false)
      declare_form(DemoForm, :edit) do
        form_field :is_active, input_type: :switch
        form_field :is_featured, input_type: :check_box, display_if: lambda(&:is_active?)
        form_field :description, input_type: :text, display_if: ->(record) { record.is_active? && !record.is_featured? }
      end

      update(demo_form, {is_active: "1", is_featured: "1", description: "Hidden"})

      expect(demo_form).to have_attributes(is_active: true, is_featured: true)
      expect(demo_form.description).not_to eq("Hidden")
    end

    it "leave out the fields of a failing dynamic section instead of failing the save" do
      demo_form = FactoryBot.create(:demo_form, user:)
      action = Catalyst::Models::Action.find_by(ct_model(DemoForm), name: "edit")
      broken = Catalyst::Models::Section.new("Broken", action, ct_model(DemoForm), nil, nil, nil, nil, dynamic: true) { raise "boom" }
      declare_form(DemoForm, :edit) { form_field :name }
      allow(ct_model(DemoForm)).to receive(:available_fields)
        .and_return(ct_model(DemoForm).available_fields.merge(edit: ct_model(DemoForm).available_fields[:edit] + [broken]))

      update(demo_form, {name: "Renamed"})

      expect(response).to have_http_status(:found)
      expect(demo_form.name).to eq("Renamed")
    end
  end

  describe "nested fields" do
    let(:job) { FactoryBot.create(:job) }
    let!(:question) { job.job_questions.create!(question: "Why?", is_required: true) }

    it "save what the nested form declares and ignore the rest" do
      update(job, {job_questions_attributes: {
        "0" => {id: question.id, question: "Why us?", created_by_id: other_user.id},
        "1734400000000" => {question: "When?", is_required: "0", created_by_id: other_user.id}
      }})

      expect(job.job_questions.pluck(:question, :is_required)).to eq([["Why us?", true], ["When?", false]])
      expect(job.job_questions.pluck(:created_by_id)).not_to include(other_user.id)
    end

    it "destroy rows" do
      update(job, {job_questions_attributes: [{id: question.id, _destroy: "1"}]})

      expect(JobQuestion.exists?(question.id)).to be(false)
    end

    it "are ignored when the form does not declare the association" do
      declare_form(Job, :edit) { form_field :title }

      update(job, {title: "Engineer", job_questions_attributes: {"0" => {question: "Extra?"}}})

      expect(job.title).to eq("Engineer")
      expect(job.job_questions.count).to eq(1)
    end

    it "save extra nested keys listed in additional_permitted_fields" do
      allow(ct_model(Job)).to receive(:additional_permitted_fields).and_return([{job_questions_attributes: [:created_by_id]}])

      update(job, {job_questions_attributes: {"0" => {id: question.id, question: "Why us?", created_by_id: other_user.id}}})

      expect(question.reload).to have_attributes(question: "Why us?", created_by_id: other_user.id)
    end

    it "save the position of rows the user can reorder" do
      demo_form = FactoryBot.create(:demo_form, user:)
      rows = %w[First Second].map { |name| demo_form.sub_forms.create!(name:) }
      positions = {"0" => {id: rows.first.id, position: 2}}
      declare_form(DemoForm, :edit) { nested_form_field(:sub_forms) { form_field :name } }
      update(demo_form, {sub_forms_attributes: positions})
      expect(demo_form.sub_forms.reload.map(&:name)).to eq(%w[First Second])

      declare_form(DemoForm, :edit) { nested_form_field(:sub_forms, is_positionable: ->(_) { true }) { form_field :name } }
      update(demo_form, {sub_forms_attributes: positions})
      expect(demo_form.sub_forms.reload.map(&:name)).to eq(%w[Second First])
    end

    it "check each row's own display_if" do
      optional = job.job_questions.create!(question: "Optional?", is_required: false)
      declare_form(Job, :edit) do
        nested_form_field :job_questions do
          form_field :question, display_if: lambda(&:is_required?)
        end
      end

      update(job, {job_questions_attributes: {"0" => {id: question.id, question: "Changed"}, "1" => {id: optional.id, question: "Changed"}}})

      expect(question.reload.question).to eq("Changed")
      expect(optional.reload.question).to eq("Optional?")
    end
  end

  describe "progressive forms" do
    it "keep undeclared values out of the draft and the record" do
      post catalyst_path(DemoForm, :create), params: {step: 0, demo_form: {
        name: "Wizard", age: 30, user_id: user.id, budget_cents: 900, sub_forms_attributes: {"0" => {name: "Child", demo_form_id: 1}}
      }}

      draft = Catalyst::FormDraft.last.data_hash
      expect(draft).to include("name" => "Wizard")
      expect(draft).not_to have_key("budget_cents")
      expect(draft["sub_forms_attributes"].values).to eq([{"name" => "Child"}])
    end
  end

  describe "a form opened from a parent's tab" do
    let(:employee_role) { catalyst_role(EmployeeLeaveBalance => %i[index show new edit], User => %i[index show]) }
    let(:user) { catalyst_sign_in(role: employee_role) }
    let(:leave_type) { FactoryBot.create(:leave_type) }
    let(:calendar_year) { FactoryBot.create(:constant, :calendar_year) }
    let(:attributes) { {leave_type_id: leave_type.id, calendar_year_id: calendar_year.id, total_credited: 5, user_id: other_user.id} }

    before do
      declare_form(EmployeeLeaveBalance, :new) do
        form_field :leave_type_id, input_type: :single_select
        form_field :calendar_year_id, input_type: :single_select
        form_field :total_credited, input_type: :decimal
      end
    end

    it "links the new record to that parent" do
      create(EmployeeLeaveBalance, attributes, associated_class: "user", associated_id: other_user.id)

      expect(EmployeeLeaveBalance.last).to have_attributes(user_id: other_user.id, total_credited: 5)
    end

    it "ignores a parent that is not the one in the query string" do
      expect { create(EmployeeLeaveBalance, attributes, associated_class: "user", associated_id: user.id) }
        .not_to change(EmployeeLeaveBalance, :count)
    end

    it "ignores a parent the user cannot see" do
      catalyst_sign_in(role: catalyst_role(EmployeeLeaveBalance => %i[index show new edit]))

      expect { create(EmployeeLeaveBalance, attributes, associated_class: "user", associated_id: other_user.id) }
        .not_to change(EmployeeLeaveBalance, :count)
    end

    it "ignores a parent without a tab for the model" do
      create(ExpenseClaim, {title: "Taxi", amount: 10, user_id: other_user.id}, associated_class: "user", associated_id: other_user.id)

      expect(ExpenseClaim.where(user_id: other_user.id)).to be_empty
    end
  end

  describe "dynamic sections" do
    let(:applicant) { FactoryBot.create(:user, ct_role: catalyst_role(JobApplication => %i[index show new], Job => %i[index])) }
    let(:job) { FactoryBot.create(:job, status: :open) }
    let!(:question) { job.job_questions.create!(question: "Why?", is_required: true) }
    let(:answers) { {"0" => {job_question_id: question.id, question: "Changed?", answer: "Because"}} }

    it "save the fields declared for the record" do
      catalyst_sign_in(applicant)

      create(JobApplication, {job_id: job.id, job_application_answers_attributes: answers, created_by_id: other_user.id})

      expect(JobApplication.last).to have_attributes(job_id: job.id, user_id: applicant.id)
      expect(JobApplication.last.created_by_id).not_to eq(other_user.id)
      expect(JobApplication.last.job_application_answers.pluck(:answer)).to eq(["Because"])
    end

    it "save when the form is opened from the parent" do
      catalyst_sign_in(applicant)

      create(JobApplication, {job_id: job.id, job_application_answers_attributes: answers}, associated_class: "job", associated_id: job.id)

      expect(JobApplication.last).to have_attributes(job_id: job.id, user_id: applicant.id)
    end
  end

  describe "dynamic: forms" do
    before do
      declare_dynamic_form(DemoForm, :edit) do |record, _associated_record|
        section "Details" do
          form_field :name
          form_field :description if record.is_featured?
        end
      end
    end

    it "save the fields the form declares for the record" do
      demo_form = FactoryBot.create(:demo_form, user:, is_featured: true)

      update(demo_form, {name: "Renamed", description: "Shown", is_active: false})

      expect(demo_form).to have_attributes(name: "Renamed", description: "Shown", is_active: true)
    end

    it "ignore the fields the form leaves out for the record" do
      demo_form = FactoryBot.create(:demo_form, user:, is_featured: false)

      update(demo_form, {name: "Renamed", description: "Hidden"})

      expect(demo_form.name).to eq("Renamed")
      expect(demo_form.description).not_to eq("Hidden")
    end
  end
end
