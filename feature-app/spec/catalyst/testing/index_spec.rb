require "rails_helper"
require_relative "../../support/sandboxed_example_groups"

RSpec.describe "catalyst_index", type: :request do
  include SandboxedExampleGroups

  let(:user) { catalyst_sign_in }
  let!(:alpha) { FactoryBot.create(:demo_form, name: "Alpha Index", status: :published, age: 25, email: "alpha@index.test", user:) }
  let!(:beta) { FactoryBot.create(:demo_form, name: "Beta Index", status: :draft, age: 70, email: "beta@index.test", user:) }

  def failure_message
    yield
    raise "expected the expectation to fail"
  rescue RSpec::Expectations::ExpectationNotMetError => e
    e.message
  end

  def decoded_filters = Catalyst::Utils.decode_filter_params(request.query_parameters["filters"])

  describe "the request" do
    it "raises instead of returning an empty page when nobody is signed in" do
      catalyst_sign_out

      expect { catalyst_index(DemoForm) }.to raise_error(Catalyst::Error, %r{/catalyst/demo_forms redirected to the sign-in page})
    end

    it "encodes each filter by its declared type" do
      catalyst_index(DemoForm, search: "Index", filters: {
        status: "draft", user_id: user, email: "beta", age: 60..80, created_at: Date.yesterday..Date.tomorrow
      })

      expect(decoded_filters).to eq(
        "search" => "Index",
        "multi_select" => {"status" => ["draft"]},
        "single_select" => {"user_id" => user.id.to_s},
        "string" => {"email" => "beta"},
        "range" => {"age" => "60 to 80"},
        "date" => {"created_at" => "#{Date.yesterday.iso8601} to #{Date.tomorrow.iso8601}"}
      )
    end

    it "sends the sort with the declared column" do
      catalyst_index(DemoForm, sort: {updated_at: :asc})

      expect(request.query_parameters["sort"]).to eq("updated_at" => {"dir" => "asc"})
    end

    it "sends page and per_page" do
      FactoryBot.create_list(:demo_form, 10, user:)

      catalyst_index(DemoForm, page: 2, per_page: 10)

      expect(request.query_parameters).to include("page" => "2", "per_page" => "10")
    end

    it "follows the redirect of an index with default filters" do
      index = catalyst_index(DemoFormDefault)

      expect(index.response).to have_http_status(:ok)
      expect(decoded_filters).to include("search" => "Alpha")
    end

    it "skips the default filters with default_filters: false" do
      catalyst_index(DemoFormDefault, default_filters: false)

      expect(request.query_parameters).to eq("clear_filters" => "true")
    end

    it "stays signed in after a request that ended in an exception" do
      expect { get catalyst_path(DemoForm, :show, DemoForm.maximum(:id) + 1) }.to raise_error(ActiveRecord::RecordNotFound)

      expect(catalyst_index(DemoForm, search: "Index")).to list_records(alpha, beta)
    end

    it "signs in the user given in as:" do
      other = FactoryBot.create(:user, ct_role: catalyst_role)

      index = catalyst_index(DemoForm, as: other)

      expect(index.response).to redirect_to("/catalyst/access-denied")
    end
  end

  describe "strictness" do
    it "raises on an undeclared filter, listing the declared ones" do
      expect { catalyst_index(DemoForm, filters: {state: "draft"}) }.to raise_error(
        ArgumentError, "DemoForm has no catalyst index filter :state. Declared: :age, :created_at, :email, :status, :updated_at, :user_id"
      )
    end

    it "raises on an undeclared sort column, listing the declared ones" do
      expect { catalyst_index(DemoForm, sort: {total: :desc}) }.to raise_error(
        ArgumentError, /DemoForm has no catalyst sort column :total\. Declared: .*:created_at.*:updated_at/
      )
    end

    it "raises on a sort direction that is not asc or desc" do
      expect { catalyst_index(DemoForm, sort: {created_at: :down}) }.to raise_error(
        ArgumentError, "Sort direction for :created_at must be :asc or :desc, got :down"
      )
    end

    it "raises when search is used on an index without a search filter" do
      expect { catalyst_index(EmployeeLeaveBalance, search: "x") }.to raise_error(
        ArgumentError, "EmployeeLeaveBalance declares no search filter on index, so search: would be ignored"
      )
    end

    it "raises on a per_page the page does not offer" do
      expect { catalyst_index(DemoForm, per_page: 7) }.to raise_error(ArgumentError, "per_page must be one of 10, 20, 50, 100, got 7")
    end

    it "raises on a time in a date filter" do
      expect { catalyst_index(DemoForm, filters: {created_at: 1.day.ago..Time.current}) }.to raise_error(
        ArgumentError, /Date filters take a range of dates, got ActiveSupport::TimeWithZone/
      )
    end

    it "raises on an advanced condition the filter type does not have" do
      expect { catalyst_index(DemoForm, advanced: [{filter: :email, condition: :between}]) }.to raise_error(
        ArgumentError, /A string filter has no condition :between\. Available: :is, :is_not, :contains/
      )
    end

    it "raises on a model without a catalyst block" do
      expect { catalyst_index(Catalyst::Permission) }.to raise_error(ArgumentError, "Catalyst::Permission has no catalyst block")
    end
  end

  describe "list_records" do
    let(:index) { catalyst_index(DemoForm, search: "Index", sort: {created_at: :asc}) }

    it "passes when exactly the given records are listed, in any order" do
      expect(index).to list_records(beta, alpha)
      expect(index).to list_records([alpha, beta])
    end

    it "checks the order with in_order" do
      expect(index).to list_records(alpha, beta).in_order
    end

    it "refuses to negate in_order, which would be ambiguous" do
      expect { expect(index).not_to list_records(beta, alpha).in_order }.to raise_error(
        ArgumentError, "list_records(...).in_order cannot be negated: assert the order you expect instead"
      )
    end

    it "fails with the missing and unexpected records" do
      other = FactoryBot.create(:demo_form, name: "Elsewhere", user:)

      message = failure_message { expect(index).to list_records(alpha, other) }

      expect(message).to eq(<<~MESSAGE.chomp)
        expected the DemoForm list to show exactly records #{alpha.id}, #{other.id}
                 but it showed records #{alpha.id}, #{beta.id}
        missing: records #{other.id}
        unexpected: records #{beta.id}
      MESSAGE
    end

    it "fails on the wrong order" do
      message = failure_message { expect(index).to list_records(beta, alpha).in_order }

      expect(message).to include("to show exactly records #{beta.id}, #{alpha.id} in that order", "but it showed records #{alpha.id}, #{beta.id}")
    end

    it "passes negated when none of the records is listed" do
      expect(catalyst_index(DemoForm, search: "Alpha Index")).not_to list_records(beta)
    end

    it "fails negated when one of the records is listed" do
      message = failure_message { expect(index).not_to list_records(beta, FactoryBot.create(:demo_form, user:)) }

      expect(message).to match(/expected the DemoForm list not to show records #{beta.id}, \d+, but it showed records #{beta.id}\z/)
    end

    it "says so when nothing is listed" do
      message = failure_message { expect(catalyst_index(DemoForm, search: "NoSuchRecord")).to list_records(alpha) }

      expect(message).to include("but it showed no records")
    end
  end

  describe "include_records" do
    let(:index) { catalyst_index(DemoForm, sort: {created_at: :asc}) }

    it "passes when the records are among the listed ones" do
      expect(index).to include_records(beta)
      expect(index).to include_records(alpha, beta).in_order
    end

    it "fails with the missing records" do
      message = failure_message { expect(catalyst_index(DemoForm, search: "Alpha Index")).to include_records(alpha, beta) }

      expect(message).to include("to include records #{alpha.id}, #{beta.id}", "missing: records #{beta.id}")
    end

    it "fails on the wrong relative order" do
      message = failure_message { expect(index).to include_records(beta, alpha).in_order }

      expect(message).to include("to include records #{beta.id}, #{alpha.id} in that order")
    end

    it "points to list_records when negated" do
      message = failure_message { expect(index).not_to include_records(alpha) }

      expect(message).to include("use `not_to list_records`")
    end
  end

  describe "list_count" do
    it "matches the count the page reports" do
      expect(catalyst_index(DemoForm, search: "Index", per_page: 10)).to list_count(2)
    end

    it "fails with the reported count" do
      message = failure_message { expect(catalyst_index(DemoForm, search: "Index")).to list_count(5) }

      expect(message).to eq("expected the DemoForm list to count 5 record(s), but it counted 2")
    end
  end

  describe "have_column" do
    let(:index) { catalyst_index(DemoForm, search: "Index") }

    it "matches a visible column, optionally with a record's value" do
      expect(index).to have_column(:status)
      expect(index).to have_column(:status).with_value(alpha, "PUBLISHED")
      expect(index).to have_column(:name).with_value(beta, /Beta/)
    end

    it "fails with the value shown" do
      message = failure_message { expect(index).to have_column(:status).with_value(alpha, "DRAFT") }

      expect(message).to eq(%(expected column :status to show "DRAFT" for record #{alpha.id}, but it shows "PUBLISHED"))
    end

    it "fails when the record is not listed" do
      other = FactoryBot.create(:demo_form, name: "Elsewhere", user:)

      message = failure_message { expect(index).to have_column(:status).with_value(other, "DRAFT") }

      expect(message).to end_with("for record #{other.id}, but that record is not listed")
    end

    it "raises on a column the index does not declare" do
      expect { expect(index).to have_column(:total) }.to raise_error(
        ArgumentError, /DemoForm has no catalyst index column :total\. Declared: .*:name.*:status/
      )
    end

    it "only matches a column hidden by default when asked with hidden" do
      FactoryBot.create(:blog_post)
      blog_index = catalyst_index(BlogPost)

      expect(blog_index).to have_column(:slug).hidden
      expect(blog_index).not_to have_column(:slug)
      expect(failure_message { expect(blog_index).to have_column(:slug) }).to start_with("expected the BlogPost list to have column :slug, but it has :")
    end
  end

  describe "card and kanban views" do
    it "reads the card view" do
      index = catalyst_index(DemoForm, search: "Index", view_type: :card)

      expect(index).to list_records(alpha, beta)
      expect(index).to have_column(:name).with_value(alpha, "Alpha Index")
      expect(index).to have_column(:status).with_value(beta, "DRAFT")
      expect(index).to list_count(2)
    end

    it "reads the kanban view" do
      index = catalyst_index(DemoForm, search: "Index", view_type: :kanban)

      expect(index).to list_records(alpha, beta)
      expect(index).to have_column(:name).with_value(alpha, "Alpha Index")
      expect(index).to have_column(:status).with_value(beta, "DRAFT")
    end

    it "raises on a view_type the page does not have" do
      expect { catalyst_index(DemoForm, view_type: :grid) }.to raise_error(
        ArgumentError, "view_type must be one of :kanban, :card, :table, got :grid"
      )
    end
  end

  describe "IndexPage" do
    it "raises when the response has no record count" do
      index = catalyst_index(DemoForm, as: FactoryBot.create(:user, ct_role: catalyst_role))

      expect { index.total_count }.to raise_error(ArgumentError, /The response has no record count: 302 response listing 0 record/)
    end
  end

  describe "the catalyst filters shared example" do
    it "defines one example per declared filter" do
      group = sandboxed_group { it_behaves_like "catalyst filters", DemoForm }

      expect(group.descendant_filtered_examples.map(&:description)).to eq([
        "filters DemoForm by search", "filters DemoForm by status", "filters DemoForm by user_id", "filters DemoForm by email",
        "filters DemoForm by age", "filters DemoForm by created_at", "filters DemoForm by updated_at"
      ])
    end

    it "fails when a filter scope raises" do
      allow(UserForm).to receive(:custom_search).and_raise(ArgumentError, "broken scope")
      group = sandboxed_group(type: :request) { it_behaves_like "catalyst filters", UserForm }
      group.run(RSpec::Core::NullReporter)

      results = group.descendant_filtered_examples.to_h { |example| [example.description, example.execution_result.status] }
      expect(results["filters UserForm by search"]).to eq(:failed)
      expect(results.except("filters UserForm by search").values).to all(eq(:passed))
    end
  end
end

RSpec.describe "catalyst filters on the feature app", type: :request do
  it_behaves_like "catalyst filters", DemoForm
  it_behaves_like "catalyst filters", UserForm
  it_behaves_like "catalyst filters", LeaveRequest
end
