require "rails_helper"
require_relative "../../support/sandboxed_example_groups"

RSpec.describe "Catalyst access helpers", type: :request do
  include SandboxedExampleGroups

  let(:owner) { FactoryBot.create(:user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, user: owner) }
  let(:viewer) { FactoryBot.create(:user, ct_role: catalyst_role(DemoForm => %i[index show])) }

  def failure_message
    yield
    raise "expected the expectation to fail"
  rescue RSpec::Expectations::ExpectationNotMetError => e
    e.message
  end

  # Makes the DemoForm index raise, with Rails rendering the error page instead of raising into the spec.
  def with_crashing_index
    env_config = Rails.application.env_config
    show_exceptions = env_config["action_dispatch.show_exceptions"]
    env_config["action_dispatch.show_exceptions"] = :all
    allow_any_instance_of(Catalyst::DemoFormController).to receive(:ct_index).and_raise("column blew up")
    yield
  ensure
    env_config["action_dispatch.show_exceptions"] = show_exceptions
  end

  describe "catalyst_access" do
    before { catalyst_sign_in(viewer) }

    it "is :allowed for a permitted page" do
      expect(catalyst_access(DemoForm, :index)).to eq(:allowed)
      expect(catalyst_access(demo_form, :show)).to eq(:allowed)
    end

    it "is :denied for an action the role lacks, and the action does not run" do
      expect(catalyst_access(demo_form, :edit)).to eq(:denied)
      expect(catalyst_access(demo_form, :update)).to eq(:denied)
      expect(catalyst_access(demo_form, :approve)).to eq(:denied)
      expect(catalyst_access(demo_form, :destroy)).to eq(:denied)
      expect(catalyst_access(demo_form, :bulk_approve)).to eq(:denied)
      expect(demo_form.reload).to be_draft
    end

    it "is :not_found for a record outside the user's policy scope" do
      leave_request = FactoryBot.create(:leave_request)
      catalyst_sign_in(role: catalyst_role(LeaveRequest => {show: :user_only}))

      expect(catalyst_access(leave_request, :show)).to eq(:not_found)
    end

    it "keeps checking as the same user after a record that was not found" do
      leave_request = FactoryBot.create(:leave_request)
      catalyst_sign_in(role: catalyst_role(LeaveRequest => %i[index show edit].index_with(:user_only)))

      expect(catalyst_access(leave_request, :show)).to eq(:not_found)
      expect(catalyst_access(leave_request, :edit)).to eq(:not_found)
      expect(catalyst_access(LeaveRequest, :index)).to eq(:allowed)
    end

    it "is :unauthenticated when nobody is signed in" do
      catalyst_sign_out

      expect(catalyst_access(DemoForm, :index)).to eq(:unauthenticated)
    end

    it "is :unauthenticated after signing out a user who already made a request" do
      expect(catalyst_access(DemoForm, :index)).to eq(:allowed)

      catalyst_sign_out

      expect(catalyst_access(DemoForm, :index)).to eq(:unauthenticated)
      expect(catalyst_access(DemoForm, :index)).to eq(:unauthenticated)
    end

    it "checks as the user who signs in after a sign-out, with or without a request in between" do
      expect(catalyst_access(demo_form, :edit)).to eq(:denied)

      catalyst_sign_out
      catalyst_sign_in(FactoryBot.create(:admin_user))
      expect(catalyst_access(demo_form, :edit)).to eq(:allowed)

      catalyst_sign_out
      expect(catalyst_access(demo_form, :edit)).to eq(:unauthenticated)
      catalyst_sign_in(viewer)
      expect(catalyst_access(demo_form, :edit)).to eq(:denied)
      expect(catalyst_access(DemoForm, :index)).to eq(:allowed)
    end

    it "does not carry a sign-out that no request used into the next example" do
      expect(catalyst_access(DemoForm, :index)).to eq(:allowed)

      result = run_sandboxed_example(type: :request) { catalyst_sign_out }
      # A plain request, as the helpers would sign the user in again.
      get catalyst_path(DemoForm, :index)

      expect(result.status).to eq(:passed)
      expect(response).to have_http_status(:ok)
    end

    it "is :error when the action raises and Rails renders the error page" do
      with_crashing_index { expect(catalyst_access(DemoForm, :index)).to eq(:error) }
    end

    it "signs in the user given in as:" do
      expect(catalyst_access(demo_form, :edit, as: FactoryBot.create(:admin_user))).to eq(:allowed)
    end

    it "takes the model and the record separately" do
      expect(catalyst_access(DemoForm, :show, demo_form)).to eq(:allowed)
    end

    it "sends placeholder params to create and update, which read the model's params before authorising" do
      catalyst_access(DemoForm, :create)

      expect(request.request_parameters).to eq("demo_form" => {"catalyst_access_probe" => "1"})
    end

    it "raises on an undeclared action" do
      expect { catalyst_access(demo_form, :publish) }.to raise_error(ArgumentError, /DemoForm has no catalyst action :publish/)
    end

    it "raises on a built-in endpoint it does not cover" do
      expect { catalyst_access(DemoForm, :export) }.to raise_error(
        ArgumentError, "DemoForm action :export is a built-in endpoint that access checks do not cover"
      )
    end

    it "raises when a member action gets no record" do
      expect { catalyst_access(DemoForm, :show) }.to raise_error(ArgumentError, "DemoForm action :show is a member action: pass a record")
    end
  end

  describe "be_allowed_to" do
    it "passes for an action the user's role grants" do
      expect(viewer).to be_allowed_to(:index, DemoForm)
      expect(viewer).to be_allowed_to(:show, demo_form)
    end

    it "passes negated for an action the role lacks" do
      expect(viewer).not_to be_allowed_to(:edit, demo_form)
    end

    it "fails with the outcome" do
      message = failure_message { expect(viewer).to be_allowed_to(:edit, demo_form) }

      expect(message).to eq("expected the user to be allowed to edit DemoForm #{demo_form.id}, but the request was denied")
    end

    it "says when the record is outside the policy scope" do
      leave_request = FactoryBot.create(:leave_request)
      employee = FactoryBot.create(:user, ct_role: catalyst_role(LeaveRequest => {show: :user_only}))

      message = failure_message { expect(employee).to be_allowed_to(:show, leave_request) }

      expect(message).to end_with("but the request was not found (the record is outside the user's policy scope)")
    end

    it "fails negated" do
      message = failure_message { expect(viewer).not_to be_allowed_to(:index, DemoForm) }

      expect(message).to eq("expected the user not to be allowed to index DemoForm, but the request went through")
    end

    it "fails both ways when the action raises" do
      with_crashing_index do
        message = failure_message { expect(viewer).to be_allowed_to(:index, DemoForm) }
        expect(message).to eq("expected the user to be allowed to index DemoForm, but the request was a server error (the action raised)")

        message = failure_message { expect(viewer).not_to be_allowed_to(:index, DemoForm) }
        expect(message).to eq("expected the user not to be allowed to index DemoForm, but the request was a server error (the action raised)")
      end
    end

    it "raises without a record or model" do
      expect { expect(viewer).to be_allowed_to(:index) }.to raise_error(ArgumentError, /be_allowed_to needs a record or a model/)
      expect { expect(viewer).not_to be_allowed_to(:index) }.to raise_error(ArgumentError, /be_allowed_to needs a record or a model/)
    end
  end

  describe "be_denied" do
    it "matches a helper result or a response sent to the access-denied page" do
      expect(catalyst_index(BlogPost, as: viewer)).to be_denied
      expect(catalyst_run(demo_form, :approve)).to be_denied
      expect(response).to be_denied
    end

    it "passes negated for a request that went through" do
      expect(catalyst_index(DemoForm, as: viewer)).not_to be_denied
    end

    it "fails with what the request returned" do
      message = failure_message { expect(catalyst_index(DemoForm, as: viewer)).to be_denied }

      expect(message).to eq("expected the request to be denied, but it returned 200")
    end

    it "fails negated" do
      message = failure_message { expect(catalyst_index(BlogPost, as: viewer)).not_to be_denied }

      expect(message).to eq("expected the request not to be denied, but it was sent to the access-denied page")
    end
  end

  describe "the catalyst access shared example" do
    def run_group(model, **options)
      group = sandboxed_group(type: :request) { it_behaves_like "catalyst access", model, **options }
      group.run(RSpec::Core::NullReporter)
      group.descendant_filtered_examples.to_h { |example| [example.description, example.execution_result] }
    end

    it "defines one example per action, expecting the allowed ones and their pairs to go through" do
      group = sandboxed_group { it_behaves_like "catalyst access", LeaveRequest, allowed: %i[index new] }

      expect(group.descendant_filtered_examples.map(&:description)).to eq([
        "allows LeaveRequest#index", "allows LeaveRequest#new", "denies LeaveRequest#show", "allows LeaveRequest#create",
        "denies LeaveRequest#edit", "denies LeaveRequest#update", "denies LeaveRequest#destroy", "denies LeaveRequest#history",
        "denies LeaveRequest#cancel", "denies LeaveRequest#approve", "denies LeaveRequest#reject"
      ])
    end

    it "leaves out the actions named in skip:" do
      group = sandboxed_group { it_behaves_like "catalyst access", LeaveRequest, allowed: :all, skip: %i[approve reject cancel history] }

      expect(group.descendant_filtered_examples.map(&:description)).to eq(
        %w[index new show create edit update destroy].map { |name| "allows LeaveRequest##{name}" }
      )
    end

    it "passes when the role matches the declaration" do
      results = run_group(LeaveRequest, allowed: %i[index show])

      expect(results.values.map(&:status)).to all(eq(:passed))
    end

    it "fails for an action the role can use but the declaration does not allow" do
      results = run_group(LeaveRequest, allowed: %i[index], role: -> { catalyst_role(LeaveRequest => %i[index show]) })

      expect(results["denies LeaveRequest#show"].status).to eq(:failed)
      expect(results["denies LeaveRequest#show"].exception.message)
        .to eq("expected LeaveRequest#show to be denied to this role, but it was allowed")
      expect(results.except("denies LeaveRequest#show").values.map(&:status)).to all(eq(:passed))
    end

    it "fails for a declared action the role cannot use" do
      results = run_group(LeaveRequest, allowed: %i[index show], role: -> { catalyst_role(LeaveRequest => %i[index]) })

      expect(results["allows LeaveRequest#show"].exception.message)
        .to start_with("expected LeaveRequest#show to be allowed to this role, but it was denied")
    end

    it "fails for an action that raises, whether it is declared allowed or denied" do
      with_crashing_index do
        allowed = run_group(DemoForm, allowed: %i[index])["allows DemoForm#index"]
        denied = run_group(DemoForm, allowed: [])["denies DemoForm#index"]

        expect(allowed.exception.message)
          .to start_with("expected DemoForm#index to be allowed to this role, but it was a server error (the action raised)")
        expect(denied.exception.message)
          .to eq("expected DemoForm#index to be denied to this role, but it was a server error (the action raised)")
      end
    end

    it "raises on an undeclared action in allowed:" do
      expect { sandboxed_group { it_behaves_like "catalyst access", LeaveRequest, allowed: %i[aprove] } }
        .to raise_error(ArgumentError, /LeaveRequest has no catalyst action :aprove/)
    end
  end
end
