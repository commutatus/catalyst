require "cm_admin/testing"
require "cm_admin/testing/helpers"
require "cm_admin/testing/request_helpers"
require "cm_admin/testing/smoke"

CmAdmin::Testing::RequestHelpers.warn_if_required_late(RSpec.world.example_groups)

RSpec.configure do |config|
  config.include CmAdmin::Testing::RequestHelpers, type: :request
end

RSpec.shared_examples "valid cm_admin model definitions" do |ignore: [], probe: true|
  CmAdmin::Testing.models.each do |cm_model|
    it "#{cm_model.name} only references things that exist" do
      issues = CmAdmin::Testing.verify(cm_model, ignore:, probe:)

      expect(issues).to be_empty, issues.join("\n")
    end
  end
end

# Overrides of cm_admin_user or cm_admin_record_for must come before the it_behaves_like line.
RSpec.shared_context "cm_admin records" do
  include CmAdmin::Testing::Helpers

  after { Warden.test_reset! }

  unless method_defined?(:cm_admin_record_for)
    define_method(:cm_admin_record_for) do |cm_model|
      factory = cm_model.name.underscore.tr("/", "_").to_sym
      FactoryBot.create(factory) if FactoryBot.factories.registered?(factory)
    end
  end
end

RSpec.shared_context "cm_admin full access" do
  include_context "cm_admin records"

  unless method_defined?(:cm_admin_user)
    define_method(:cm_admin_user) { CmAdmin::Testing.create_user(cm_role: CmAdmin::Testing.full_access_role) }
  end

  before { cm_admin_sign_in(cm_admin_user) }
end

RSpec.shared_examples "cm_admin pages render" do |skip: [], only: nil|
  include_context "cm_admin full access"

  CmAdmin::Testing.models.each do |cm_model|
    CmAdmin::Testing::Smoke.pages_for(cm_model).each do |page|
      next if page.matches?(skip) || (only && !page.matches?(only))

      it "renders #{page.id}" do
        # Index pages get a record too: an empty table renders no columns, so nothing would be exercised.
        record = cm_admin_record_for(cm_model)
        skip "no record for #{cm_model.name}: add a factory or define cm_admin_record_for" if page.needs_record? && record.nil?

        path = page.path(record)
        errors = CmAdmin::Testing::Smoke.capture_errors do
          cm_admin_request(:get, path, headers: page.turbo_stream? ? {"Accept" => "text/vnd.turbo-stream.html"} : {})
          # An index with default filters redirects to itself with the filters in the URL.
          2.times { follow_redirect! if response.redirect? }
        end

        expect(request.path).not_to end_with("/access-denied"), "#{page.id} was denied to the signed-in user"
        expect(response).to have_http_status(:ok), "GET #{path} returned #{response.status}"
        expect(errors).to be_empty, errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
        expect(response.body).not_to include(CmAdmin::Testing::SWALLOWED_ERROR_MARKER)
      end
    end
  end
end

RSpec.shared_examples "cm_admin filters" do |model|
  include_context "cm_admin full access"

  cm_model = CmAdmin::Testing::Dsl.model(model)
  filters = CmAdmin::Testing::Dsl.filters(CmAdmin::Testing::Dsl.action(cm_model, :index))

  filters.each do |filter|
    sample = CmAdmin::Testing::DslVerifier::SAMPLE_FILTER_VALUES.fetch(filter.filter_type)
    options = (filter.filter_type == :search) ? {search: sample} : {filters: {filter.db_column_name => sample}}
    name = (filter.filter_type == :search) ? "search" : filter.db_column_name

    it "filters #{cm_model.name} by #{name}" do
      # A record makes the filter run against a table that renders rows when the sample happens to match.
      cm_admin_record_for(cm_model)

      errors = CmAdmin::Testing::Smoke.capture_errors { cm_admin_index(model, default_filters: false, **options) }

      expect(request.path).not_to end_with("/access-denied"), "#{cm_model.name}#index was denied to the signed-in user"
      expect(response).to have_http_status(:ok), "filtering #{cm_model.name} by #{name} returned #{response.status}"
      expect(errors).to be_empty, errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
      expect(response.body).not_to include(CmAdmin::Testing::SWALLOWED_ERROR_MARKER)
    end
  end
end

# allowed: lists the actions the role may use (:new covers create, :edit covers update); every other
# action of the model must be denied. role: is a block building the role under test; without it the
# role is built from allowed:, which checks that cm-admin enforces exactly what was granted.
RSpec.shared_examples "cm_admin access" do |model, allowed:, role: nil, skip: []|
  include_context "cm_admin records"

  cm_model = CmAdmin::Testing::Dsl.model(model)
  allowed_names = CmAdmin::Testing::AccessProbe.allowed_names(cm_model, allowed)
  skipped = Array(skip).map { |name| CmAdmin::Testing::Dsl.action(cm_model, name).name }

  CmAdmin::Testing::AccessProbe.actions(cm_model).each do |action|
    next if skipped.include?(action.name)

    expected_allowed = allowed_names.include?(action.name)

    it "#{expected_allowed ? "allows" : "denies"} #{cm_model.name}##{action.name}" do
      record = cm_admin_record_for(cm_model)
      skip "no record for #{cm_model.name}: add a factory or define cm_admin_record_for" if record.nil?
      cm_admin_sign_in(role: role ? instance_exec(&role) : cm_admin_role(model => allowed))

      outcome = cm_admin_access(record, action.name)

      if expected_allowed
        expect(outcome).to eq(:allowed), "expected #{cm_model.name}##{action.name} to be allowed to this role, but it was #{outcome}"
      else
        expect(outcome == :allowed).to be_falsey, "expected #{cm_model.name}##{action.name} to be denied to this role, but it was allowed"
      end
    end
  end
end
