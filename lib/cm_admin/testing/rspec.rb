require "cm_admin/testing"

module CmAdmin
  module Testing
    # Pages a signed-in admin can open with a plain GET: index, new, show, edit and every tab.
    module Smoke
      Page = Struct.new(:cm_model, :action) do
        def member? = action.path.to_s.include?(":id")

        def id = "#{cm_model.name}##{action.name}"

        def path(record = nil)
          suffix = action.path.to_s.sub(":id", record&.id.to_s).delete_prefix("/")
          [CmAdmin::Engine.mount_path, cm_model.name.tableize, suffix.presence].compact.join("/")
        end
      end

      PAGE_ACTIONS = %w[index new show edit history].freeze

      class ErrorCollector
        attr_reader :errors

        def initialize = @errors = []

        def report(error, **) = @errors << error
      end

      class << self
        def pages_for(cm_model)
          cm_model.available_actions.select { |action| page?(action) }.map { |action| Page.new(cm_model, action) }
        end

        # cm-admin rescues a failing column or field, renders "ERR: Contact Support" and reports the
        # error, so the response is still a 200. Collecting the reports is what makes those fail.
        def capture_errors
          collector = ErrorCollector.new
          Rails.error.subscribe(collector)
          yield
          collector.errors
        ensure
          Rails.error.unsubscribe(collector)
        end

        private

        def page?(action)
          return false unless action.verb.to_s == "get"

          PAGE_ACTIONS.include?(action.name) || (action.action_type.to_s == "tab" && action.name.present?)
        end
      end
    end
  end
end

RSpec.shared_examples "a valid cm_admin configuration" do |ignore: [], probe: true|
  CmAdmin::Testing.models.each do |cm_model|
    it "#{cm_model.name} only references things that exist" do
      issues = CmAdmin::Testing.verify(cm_model, ignore:, probe:)

      expect(issues).to be_empty, issues.join("\n")
    end
  end
end

# Signs in a user whose role has every permission. Run it from a group with `type: :request`.
# To change the defaults, define `cm_admin_user` or `cm_admin_record_for(cm_model)` (the record that
# show, edit and tab pages open) in the including group, above the `it_behaves_like` line.
RSpec.shared_examples "cm_admin pages render" do |skip: [], only: nil|
  include Warden::Test::Helpers

  models = CmAdmin::Testing.models
  models = models.select { |cm_model| Array(only).include?(cm_model.name) } if only

  unless method_defined?(:cm_admin_user)
    define_method(:cm_admin_user) do
      cm_role = CmAdmin::Testing.grant_full_access(FactoryBot.create(:cm_role))
      FactoryBot.create(CmAdmin.config.user_class.model_name.singular.to_sym, cm_role:)
    end
  end

  before do
    user = cm_admin_user
    login_as(user, scope: defined?(Devise) ? Devise::Mapping.find_scope!(user) : :user)
  end

  after { Warden.test_reset! }

  unless method_defined?(:cm_admin_record_for)
    define_method(:cm_admin_record_for) do |cm_model|
      factory = cm_model.name.underscore.tr("/", "_").to_sym
      FactoryBot.create(factory) if defined?(FactoryBot) && FactoryBot.factories.registered?(factory)
    end
  end

  models.each do |cm_model|
    CmAdmin::Testing::Smoke.pages_for(cm_model).each do |page|
      next if skip.any? { |pattern| pattern === page.id || pattern === cm_model.name }

      it "renders #{page.id}" do
        # Index pages get a record too: an empty table renders no columns, so nothing would be exercised.
        record = cm_admin_record_for(cm_model)
        skip "no record for #{cm_model.name}: add a factory or define cm_admin_record_for" if page.member? && record.nil?

        errors = CmAdmin::Testing::Smoke.capture_errors do
          get page.path(record)
          # An index with default filters redirects to itself with the filters in the URL.
          2.times { follow_redirect! if response.redirect? }
        end

        expect(request.path).not_to end_with("/access-denied"), "#{page.id} was denied to the signed-in user"
        expect(response).to have_http_status(:ok), "GET #{page.path(record)} returned #{response.status}"
        expect(errors).to be_empty, errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
        expect(response.body).not_to include(CmAdmin::Testing::SWALLOWED_ERROR_MARKER)
      end
    end
  end
end
