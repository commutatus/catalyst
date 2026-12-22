require "catalyst/testing"
require "catalyst/testing/helpers"
require "catalyst/testing/request_helpers"
require "catalyst/testing/smoke"

Catalyst::Testing::RequestHelpers.warn_if_required_late(RSpec.world.example_groups)

RSpec.configure do |config|
  config.include Catalyst::Testing::RequestHelpers, type: :request
end

RSpec.shared_examples "valid catalyst model definitions" do |ignore: [], probe: true|
  Catalyst::Testing.models.each do |ct_model|
    it "#{ct_model.name} only references things that exist" do
      issues = Catalyst::Testing.verify(ct_model, ignore:, probe:)

      expect(issues).to be_empty, issues.join("\n")
    end
  end
end

# Overrides of catalyst_user or catalyst_record_for must come before the it_behaves_like line.
RSpec.shared_context "catalyst records" do
  include Catalyst::Testing::Helpers

  after { Warden.test_reset! }

  unless method_defined?(:catalyst_record_for)
    define_method(:catalyst_record_for) do |ct_model|
      factory = ct_model.singular_route_key.to_sym
      FactoryBot.create(factory) if FactoryBot.factories.registered?(factory)
    end
  end
end

RSpec.shared_context "catalyst full access" do
  include_context "catalyst records"

  unless method_defined?(:catalyst_user)
    define_method(:catalyst_user) { Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role) }
  end

  before { catalyst_sign_in(catalyst_user) }
end

RSpec.shared_examples "catalyst pages render" do |skip: [], only: nil|
  include_context "catalyst full access"

  Catalyst::Testing.models.each do |ct_model|
    Catalyst::Testing::Smoke.pages_for(ct_model).each do |page|
      next if page.matches?(skip) || (only && !page.matches?(only))

      it "renders #{page.id}" do
        # Index pages get a record too: an empty table renders no columns, so nothing would be exercised.
        record = catalyst_record_for(ct_model)
        skip "no record for #{ct_model.name}: add a factory or define catalyst_record_for" if page.needs_record? && record.nil?

        path = page.path(record)
        errors = Catalyst::Testing::Smoke.capture_errors do
          Catalyst::Testing.ignoring_display_if(ct_model, page.action) do
            catalyst_request(:get, path, headers: page.turbo_stream? ? {"Accept" => "text/vnd.turbo-stream.html"} : {})
            # An index with default filters redirects to itself with the filters in the URL.
            2.times { follow_redirect! if response.redirect? }
          end
        end

        expect(request.path).not_to end_with("/access-denied"), "#{page.id} was denied to the signed-in user"
        expect(response).to have_http_status(:ok), "GET #{path} returned #{response.status}"
        expect(errors).to be_empty, errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
        expect(response.body).not_to include(Catalyst::Testing::SWALLOWED_ERROR_MARKER)
      end
    end
  end
end

RSpec.shared_examples "catalyst filters" do |model|
  include_context "catalyst full access"

  ct_model = Catalyst::Testing::Dsl.model(model)
  filters = Catalyst::Testing::Dsl.filters(Catalyst::Testing::Dsl.action(ct_model, :index))

  filters.each do |filter|
    sample = Catalyst::Testing::DslVerifier::SAMPLE_FILTER_VALUES.fetch(filter.filter_type)
    options = (filter.filter_type == :search) ? {search: sample} : {filters: {filter.db_column_name => sample}}
    name = (filter.filter_type == :search) ? "search" : filter.db_column_name

    it "filters #{ct_model.name} by #{name}" do
      # A record makes the filter run against a table that renders rows when the sample happens to match.
      catalyst_record_for(ct_model)

      errors = Catalyst::Testing::Smoke.capture_errors { catalyst_index(model, default_filters: false, **options) }

      expect(request.path).not_to end_with("/access-denied"), "#{ct_model.name}#index was denied to the signed-in user"
      expect(response).to have_http_status(:ok), "filtering #{ct_model.name} by #{name} returned #{response.status}"
      expect(errors).to be_empty, errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
      expect(response.body).not_to include(Catalyst::Testing::SWALLOWED_ERROR_MARKER)
    end
  end
end

# allowed: lists the actions the role may use (:new covers create, :edit covers update); every other
# action of the model must be denied. role: is a block building the role under test; without it the
# role is built from allowed:, which checks that Catalyst enforces exactly what was granted.
RSpec.shared_examples "catalyst access" do |model, allowed:, role: nil, skip: []|
  include_context "catalyst records"

  ct_model = Catalyst::Testing::Dsl.model(model)
  allowed_names = Catalyst::Testing::AccessProbe.allowed_names(ct_model, allowed)
  skipped = Array(skip).map { |name| Catalyst::Testing::Dsl.action(ct_model, name).name }

  Catalyst::Testing::AccessProbe.actions(ct_model).each do |action|
    next if skipped.include?(action.name)

    expected_allowed = allowed_names.include?(action.name)

    it "#{expected_allowed ? "allows" : "denies"} #{ct_model.name}##{action.name}" do
      record = catalyst_record_for(ct_model)
      skip "no record for #{ct_model.name}: add a factory or define catalyst_record_for" if record.nil?
      catalyst_sign_in(role: role ? instance_exec(&role) : catalyst_role(model => allowed))

      outcome = Catalyst::Testing.ignoring_display_if(ct_model, action) { catalyst_access(record, action.name) }

      if expected_allowed
        expect(outcome).to eq(:allowed), "expected #{ct_model.name}##{action.name} to be allowed to this role, but it was #{catalyst_outcome_label(outcome)}"
      else
        # A crash doesn't show that the role was kept out, so it isn't a denial.
        actual = (outcome == :error) ? catalyst_outcome_label(outcome) : "allowed"
        expect(%i[allowed error].include?(outcome)).to be_falsey, "expected #{ct_model.name}##{action.name} to be denied to this role, but it was #{actual}"
      end
    end
  end
end
