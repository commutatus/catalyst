require "cm_admin/testing"
require "cm_admin/testing/helpers"
require "cm_admin/testing/smoke"

RSpec.configure do |config|
  config.include CmAdmin::Testing::Helpers, cm_admin: true

  config.before(:each, cm_admin: true) do
    @cm_admin_error_collector = CmAdmin::Testing::ErrorCollector.new(source: CmAdmin::ERROR_SOURCE).start
  end

  config.after(:each, cm_admin: true) do
    Warden.test_reset!
    collector = @cm_admin_error_collector
    collector.stop
    expect(collector.errors).to be_empty, "cm-admin rescued and reported an error during this example:\n#{collector.summary}"
  end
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
RSpec.shared_examples "cm_admin pages render" do |skip: [], only: nil|
  include CmAdmin::Testing::Helpers

  unless method_defined?(:cm_admin_user)
    define_method(:cm_admin_user) { CmAdmin::Testing.create_user(cm_role: CmAdmin::Testing.full_access_role) }
  end

  before { cm_admin_sign_in(cm_admin_user) }

  after { Warden.test_reset! }

  unless method_defined?(:cm_admin_record_for)
    define_method(:cm_admin_record_for) do |cm_model|
      factory = cm_model.name.underscore.tr("/", "_").to_sym
      FactoryBot.create(factory) if FactoryBot.factories.registered?(factory)
    end
  end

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
