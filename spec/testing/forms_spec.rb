require "rails_helper"

RSpec.describe "Catalyst form helpers", type: :request do
  let!(:user) { catalyst_sign_in }
  let(:leave_type) { FactoryBot.create(:leave_type, name: "Casual") }

  def failure_message
    yield
    raise "expected the expectation to fail"
  rescue RSpec::Expectations::ExpectationNotMetError => e
    e.message
  end

  describe "catalyst_create" do
    it "posts the attributes under the model's param key and returns the created record" do
      result = catalyst_create(LeaveType, name: "Sabbatical", annual_quota: 3, apply_before_days: 1)

      expect(request.method).to eq("POST")
      expect(request.path).to eq("/catalyst/leave_types")
      expect(request.request_parameters).to eq("leave_type" => {"name" => "Sabbatical", "annual_quota" => "3", "apply_before_days" => "1"})
      expect(result.record).to have_attributes(name: "Sabbatical", annual_quota: 3)
      expect(result).to create_record(LeaveType).with(name: "Sabbatical", annual_quota: 3)
    end

    it "reads the validation errors of a form that was rendered again" do
      result = catalyst_create(LeaveType, name: "", annual_quota: 500)

      expect(result.record).to be_nil
      expect(result).not_to create_record(LeaveType)
      expect(result).to have_validation_error(:name, "can't be blank")
      expect(result).to have_validation_error(:annual_quota, /less than or equal to 365/)
      expect(result).not_to have_validation_error(:apply_before_days)
    end

    it "maps nested fields to _attributes" do
      result = catalyst_create(Job, title: "Engineer", status: "open",
        job_questions: [{question: "Why us?", is_required: true}, {question: "Notice period?"}])

      expect(request.request_parameters.dig("job", "job_questions_attributes")).to eq(
        "0" => {"question" => "Why us?", "is_required" => "true"}, "1" => {"question" => "Notice period?"}
      )
      expect(result).to create_record(Job).with(title: "Engineer")
      expect(result.record.job_questions.pluck(:question)).to contain_exactly("Why us?", "Notice period?")
    end

    it "submits a progressive form as its last step" do
      result = catalyst_create(DemoForm, name: "Wizard", age: 30, user_id: user.id)

      last_step = Catalyst::Model.find_by(name: "DemoForm").find_action("new").steps.size - 1
      expect(request.request_parameters["step"]).to eq(last_step.to_s)
      expect(result).to create_record(DemoForm).with(name: "Wizard", age: 30, user: user)
    end

    it "is denied without the permission" do
      catalyst_sign_in(role: catalyst_role(LeaveType => %i[index show]))

      result = catalyst_create(LeaveType, name: "Sabbatical", annual_quota: 3)

      expect(result).to be_denied
      expect(result).not_to create_record(LeaveType)
    end

    describe "strictness" do
      it "raises on an attribute that is not a form field of ct_new" do
        expect { catalyst_create(LeaveType, name: "x", status: "inactive") }.to raise_error(
          ArgumentError, /\ALeaveType has no catalyst form field on :new :status\. Declared: :annual_quota, :apply_before_days, .*:name\z/
        )
      end

      it "raises on an attribute that is not a field of the nested form" do
        expect { catalyst_create(Job, title: "x", job_questions: [{position: 1}]) }.to raise_error(
          ArgumentError, "Job has no catalyst form field in :job_questions on :new :position. Declared: :is_required, :question"
        )
      end

      it "accepts the fields of a form that declares them while it renders" do
        job = FactoryBot.create(:job, status: :open)

        expect(catalyst_create(JobApplication, job_id: job.id)).to create_record(JobApplication).with(job:)
      end
    end
  end

  describe "catalyst_update" do
    it "patches the record and returns it reloaded" do
      result = catalyst_update(leave_type, name: "Earned", annual_quota: 12)

      expect(request.method).to eq("PATCH")
      expect(request.path).to eq("/catalyst/leave_types/#{leave_type.id}")
      expect(result).to succeed
      expect(result.record).to have_attributes(id: leave_type.id, name: "Earned", annual_quota: 12)
    end

    it "reads the validation errors and leaves the record unchanged" do
      result = catalyst_update(leave_type, name: "")

      expect(result).not_to succeed
      expect(result).to have_validation_error(:name, "can't be blank")
      expect(leave_type.reload.name).to eq("Casual")
    end

    it "updates nested records by id and removes them with _destroy" do
      job = FactoryBot.create(:job)
      kept = FactoryBot.create(:job_question, job:, question: "Old wording?")
      removed = FactoryBot.create(:job_question, job:)

      result = catalyst_update(job, job_questions: [{id: kept.id, question: "New wording?"}, {id: removed.id, _destroy: "1"}])

      expect(result).to succeed
      expect(job.job_questions.reload.pluck(:question)).to eq(["New wording?"])
    end

    it "is not a save when the request was sent to the sign-in page" do
      catalyst_sign_out

      result = catalyst_update(leave_type, name: "Changed")

      expect(result).not_to succeed
      expect(result.outcome).to eq("it was redirected to the sign-in page (nobody is signed in)")
      expect(leave_type.reload.name).to eq("Casual")
    end

    it "raises on a model without an edit action" do
      application = JobApplication.create!(job: FactoryBot.create(:job, status: :open), user:)

      expect { catalyst_update(application, {}) }.to raise_error(ArgumentError, /JobApplication has no catalyst action :edit/)
    end

    it "raises on an attribute that is not a form field of ct_edit" do
      expect { catalyst_update(leave_type, expiry_days: 3, status: "x") }.to raise_error(
        ArgumentError, /LeaveType has no catalyst form field on :edit :status\. Declared: /
      )
    end
  end

  describe "create_record" do
    it "fails with the outcome when nothing was created" do
      message = failure_message { expect(catalyst_create(LeaveType, name: "")).to create_record(LeaveType) }

      expect(message).to eq(%(expected a LeaveType to be created, but it failed with "Name can't be blank"))
    end

    it "fails with the attributes that differ" do
      result = catalyst_create(LeaveType, name: "Sabbatical", annual_quota: 3)

      message = failure_message { expect(result).to create_record(LeaveType).with(name: "Sabbatical", annual_quota: 5) }

      expect(message).to eq("expected the created LeaveType to have the given attributes, but annual_quota: expected 5, got 3")
    end

    it "accepts matchers as attribute values" do
      expect(catalyst_create(LeaveType, name: "Sabbatical", annual_quota: 3)).to create_record(LeaveType).with(name: a_string_starting_with("Sab"))
    end

    it "fails negated when a record was created" do
      result = catalyst_create(LeaveType, name: "Sabbatical", annual_quota: 3)

      expect(failure_message { expect(result).not_to create_record(LeaveType) })
        .to eq("expected no LeaveType to be created, but record #{result.record.id} was")
    end
  end

  describe "have_validation_error" do
    let(:result) { catalyst_create(LeaveType, name: "", annual_quota: 3) }

    it "fails with the errors the form showed" do
      message = failure_message { expect(result).to have_validation_error(:annual_quota, "must be greater than 0") }

      expect(message).to eq(
        %(expected a validation error on :annual_quota saying "must be greater than 0", but the form showed "Name can't be blank")
      )
    end

    it "fails with the outcome when the form was saved" do
      saved = catalyst_create(LeaveType, name: "Sabbatical", annual_quota: 3)

      expect(failure_message { expect(saved).to have_validation_error(:name) })
        .to eq("expected a validation error on :name, but it was saved")
    end

    it "fails negated with the messages on that attribute" do
      expect(failure_message { expect(result).not_to have_validation_error(:name) })
        .to eq(%(expected no validation error on :name, but the form showed "can't be blank"))
    end

    it "keeps apart errors on attributes whose names start the same, validated virtual attributes and errors on :base" do
      ar_model = Class.new do
        include ActiveModel::Model
        include ActiveModel::Attributes

        attribute :name
        attribute :name_prefix
        attribute :password
        attr_accessor :terms

        validates :password, confirmation: true
        validates :terms, acceptance: true

        def self.name = "Code"

        def self.reflect_on_all_associations = []
      end
      response = ActionDispatch::TestResponse.new(200, {}, [<<~HTML])
        <div class="flag-alert"><div class="alert-banner-text"><ul>
          <li>Name prefix can't be blank</li><li>Codes must be unique per team</li>
          <li>Base price must be positive</li><li>Password confirmation doesn't match Password</li>
          <li>Terms must be accepted</li>
        </ul></div></div>
      HTML
      result = Catalyst::Testing::FormResult.new(Struct.new(:ar_model).new(ar_model), nil, response, nil)

      expect(result).not_to have_validation_error(:name)
      expect(result).to have_validation_error(:name_prefix, "can't be blank")
      expect(result).not_to have_validation_error(:password)
      expect(result).to have_validation_error(:password_confirmation, "doesn't match Password")
      expect(result.error_messages_for(:base)).to eq(["Codes must be unique per team", "Base price must be positive"])
    end

    it "finds an error reported on an association by its foreign key field" do
      invalid = catalyst_create(DemoForm, name: "Wizard", age: 30)

      expect(invalid).to have_validation_error(:user_id, "must exist")
    end
  end

  describe "catalyst_form" do
    it "opens the new form of a model" do
      form = catalyst_form(LeaveType, :new)

      expect(request.path).to eq("/catalyst/leave_types/new")
      expect(form).to have_form_field(:name).and have_form_field(:expiry_days)
    end

    it "opens the edit form of a record" do
      form = catalyst_form(leave_type)

      expect(request.path).to eq("/catalyst/leave_types/#{leave_type.id}/edit")
      expect(form).to have_form_field(:name)
    end

    it "does not match a field its display_if hides" do
      expect(catalyst_form(leave_type)).not_to have_form_field(:expiry_days)
      compensatory = LeaveType.find_by(is_compensatory: true) || FactoryBot.create(:leave_type, :compensatory)
      expect(catalyst_form(compensatory)).to have_form_field(:expiry_days)
    end

    it "matches disabled fields with disabled" do
      form = catalyst_form(leave_type)

      expect(form).to have_form_field(:is_compensatory).disabled
      expect(form).not_to have_form_field(:name).disabled
    end

    it "matches hidden fields with hidden only" do
      job = FactoryBot.create(:job, status: :open)
      form = catalyst_form(JobApplication, :new, params: {associated_class: "job", associated_id: job.id.to_s})

      expect(form).to have_form_field(:job_id).hidden
      expect(form).not_to have_form_field(:job_id)
      expect(form).to have_form_field(:job_title).disabled
      expect(form).not_to have_form_field(:job_title).hidden
    end

    it "fails with the fields the form renders" do
      message = failure_message { expect(catalyst_form(leave_type)).to have_form_field(:expiry_days) }

      expect(message).to start_with("expected the LeaveType edit form to have field :expiry_days, but it renders :name, :annual_quota")
    end

    it "fails negated" do
      message = failure_message { expect(catalyst_form(leave_type)).not_to have_form_field(:is_compensatory).disabled }

      expect(message).to eq("expected the LeaveType edit form not to have disabled field :is_compensatory, but it does")
    end

    it "raises on a field the form does not declare" do
      expect { expect(catalyst_form(leave_type)).to have_form_field(:status) }.to raise_error(
        ArgumentError, /LeaveType has no catalyst form field on :edit :status/
      )
    end

    it "raises for other actions" do
      expect { catalyst_form(leave_type, :show) }.to raise_error(
        ArgumentError, "catalyst_form opens the new and edit forms; use catalyst_open for the form of action :show"
      )
    end
  end
end
