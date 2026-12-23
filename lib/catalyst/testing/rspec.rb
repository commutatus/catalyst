require "catalyst/testing"
require "catalyst/testing/helpers"
require "catalyst/testing/request_helpers"
require "catalyst/testing/smoke"
require "catalyst/testing/option_search"
require "catalyst/testing/action_press"
require "catalyst/testing/outside_calls"

Catalyst::Testing::RequestHelpers.warn_if_required_late(RSpec.world.example_groups)

RSpec.configure do |config|
  config.include Catalyst::Testing::RequestHelpers, type: :request
end

RSpec.shared_examples "valid catalyst model definitions" do |ignore: [], probe: true, models: Catalyst::Testing.models|
  models.each do |ct_model|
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
    define_method(:catalyst_record_for) { |ct_model| Catalyst::Testing::Records.create(ct_model.singular_route_key.to_sym) }
  end

  def catalyst_record!(ct_model)
    record = catalyst_record_for(ct_model)
    return record if record

    message = "no record for #{ct_model.name}: add a :#{ct_model.singular_route_key} factory or fabricator, " \
      "define catalyst_record_for, or leave it out with skip:"
    Catalyst::Testing.engine_model?(ct_model) ? skip(message) : RSpec::Expectations.fail_with(message)
  end

  # An empty table renders no columns, so listing nothing would pass without testing anything. A host app has no
  # factories for the engine's own models, and their empty lists still have to open.
  def catalyst_listed_record!(ct_model)
    Catalyst::Testing.engine_model?(ct_model) ? catalyst_record_for(ct_model) : catalyst_record!(ct_model)
  end
end

RSpec.shared_context "catalyst full access" do
  include_context "catalyst records"

  unless method_defined?(:catalyst_user)
    define_method(:catalyst_user) { Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role) }
  end

  before { catalyst_sign_in(catalyst_user) }

  # Catalyst can hide an error in a page that still loads, so the errors it reported count too.
  def expect_catalyst_page(description, errors)
    expect(request.path).not_to end_with("/access-denied"), "#{description} was denied to the signed-in user"
    expect(response).to have_http_status(:ok), "#{description} returned #{response.status}"
    expect(errors).to be_empty, errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
    expect(response.body).not_to include(Catalyst::Testing::SWALLOWED_ERROR_MARKER)
  end
end

RSpec.shared_examples "catalyst pages render" do |skip: [], only: nil|
  include_context "catalyst full access"

  Catalyst::Testing.models.each do |ct_model|
    Catalyst::Testing::Smoke.pages_for(ct_model).each do |page|
      next if page.matches?(skip) || (only && !page.matches?(only))

      it "renders #{page.id}" do
        record =
          if page.needs_record? then catalyst_record!(ct_model)
          elsif page.lists_records? then catalyst_listed_record!(ct_model)
          else catalyst_record_for(ct_model)
          end
        path = page.path(record)
        errors = Catalyst::Testing::Smoke.capture_errors do
          Catalyst::Testing.ignoring_display_if(ct_model, page.action) do
            catalyst_request(:get, path, headers: page.turbo_stream? ? Catalyst::Testing::Helpers::TURBO_STREAM_HEADERS : {})
            # An index with default filters redirects to itself with the filters in the URL.
            2.times { follow_redirect! if response.redirect? }
          end
        end

        expect_catalyst_page("#{page.id} (GET #{path})", errors)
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
      catalyst_listed_record!(ct_model)
      errors = Catalyst::Testing::Smoke.capture_errors { catalyst_index(model, default_filters: false, **options) }

      expect_catalyst_page("filtering #{ct_model.name} by #{name}", errors)
    end
  end
end

RSpec.shared_examples "catalyst option search" do |skip: [], models: Catalyst::Testing.host_models|
  include_context "catalyst full access"

  models.each do |ct_model|
    Catalyst::Testing::OptionSearch.selects_for(ct_model).each do |select|
      next if select.matches?(skip)

      it "finds the options of #{select.id} by their label" do
        record = catalyst_record!(ct_model)
        user = @catalyst_signed_in_user

        problem = Current.set(user:) do
          Catalyst::Testing::OptionSearch.new(select, record, user:) do |klass|
            option_model = Catalyst::Model.find_by(name: klass.name)
            option_model ? catalyst_record_for(option_model) : Catalyst::Testing::Records.create_for(klass)
          end.problem
        end

        expect(problem).to be_nil, "#{select.id} #{problem}"
      end
    end
  end
end

# Presses every custom and bulk action once. An action may refuse the record; it may not crash.
RSpec.shared_examples "catalyst actions run" do |skip: [], models: Catalyst::Testing.host_models|
  include_context "catalyst full access"

  around do |example|
    adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = adapter
  end

  models.each do |ct_model|
    Catalyst::Testing::ActionPress.all_for(ct_model).each do |press|
      next if press.matches?(skip)

      it "runs #{press.id}" do
        record = press.offered_record(catalyst_record!(ct_model), user: @catalyst_signed_in_user)
        skip_to_own_spec("not offered for any record the factory builds") if record.nil?

        result = nil
        hosts = Catalyst::Testing::OutsideCalls.block { result = press_catalyst_action(press, record) }
        skip_to_own_spec("calls #{hosts.join(", ")}", advice: ", with that service stubbed") if hosts.any?
        skip_to_own_spec("not offered to the signed-in user") if result.denied?

        expect(result.crashes).to be_empty, result.crashes.map { |error| "#{press.id} #{crash_report(error)}" }.join("\n")
        expect(result).to be_ran, "#{press.id}: #{result.outcome}"
      rescue Catalyst::Testing::Helpers::UnfilledForm => error
        skip_to_own_spec(error.message)
      end
    end
  end

  def press_catalyst_action(press, record)
    return catalyst_press(press.ct_model, press.action.name, records: [record]) if press.bulk?

    catalyst_press(press.member? ? record : press.ct_model, press.action.name)
  end

  def skip_to_own_spec(reason, advice: "") = skip("#{reason}: test it in a spec of its own#{advice}")

  def crash_report(error)
    ["crashed with #{error.class}: #{error.message}", *Rails.backtrace_cleaner.clean(error.backtrace.to_a).first(3)].join("\n")
  end
end

# Every check that needs no input from the app, for every model the app declares. skip: takes the names the page
# checks take, or the id of a select; ignore: and probe: go to the definition check.
RSpec.shared_examples "a catalyst host app" do |skip: [], ignore: [], probe: true|
  skipped = Array(skip)
  models = Catalyst::Testing.host_models

  it_behaves_like("valid catalyst model definitions", ignore:, probe:, models:)
  it_behaves_like("catalyst pages render", skip: [*skipped, Catalyst::Testing::ENGINE_MODEL])

  models.each do |ct_model|
    index = ct_model.find_action("index")
    next if index.nil? || Catalyst::Testing::Dsl.filters(index).empty?
    next if Catalyst::Testing.listed?(skipped, ct_model.name, "#{ct_model.name}#index")

    it_behaves_like "catalyst filters", ct_model
  end

  it_behaves_like("catalyst option search", skip: skipped, models:)
  it_behaves_like("catalyst actions run", skip: skipped, models:)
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
      record = catalyst_record!(ct_model)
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
