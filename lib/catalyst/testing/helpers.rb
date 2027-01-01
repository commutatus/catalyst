require "catalyst/testing/dsl"
require "catalyst/testing/paths"
require "catalyst/testing/roles"
require "catalyst/testing/index_request"
require "catalyst/testing/index_page"
require "catalyst/testing/action_request"
require "catalyst/testing/action_result"
require "catalyst/testing/action_modal"
require "catalyst/testing/action_form"
require "catalyst/testing/offered_actions"
require "catalyst/testing/access_probe"
require "catalyst/testing/form_request"
require "catalyst/testing/form_result"
require "catalyst/testing/form_page"
require "catalyst/testing/show_page"

module Catalyst
  module Testing
    # Plain methods with no RSpec dependency, so the same module can back other test frameworks.
    module Helpers
      include Warden::Test::Helpers

      UnfilledForm = Class.new(Catalyst::Error)

      TURBO_STREAM_HEADERS = {"Accept" => "text/vnd.turbo-stream.html"}.freeze

      # No keyword arguments here: Ruby would read `Invoice => %i[index]` as keywords.
      def catalyst_role(permissions = {})
        Roles.build(permissions)
      end

      # Signs in the given user, or a new one. Without a role, the new user's role has every permission the
      # permissions screen could grant (all actions, `all` scope); `display_if` still applies.
      def catalyst_sign_in(user = nil, role: nil)
        user ||= Catalyst::Testing.create_user(ct_role: role || Catalyst::Testing.full_access_role)
        if role && user.ct_role != role
          user.ct_role = role
          # Only the role changes here, so the host app's other validations (a password still in memory, say) must not get in the way.
          user.save!(validate: false)
        end
        @catalyst_signed_in_user = user
        login_as(user, scope: Catalyst::Testing.warden_scope(user))
        user
      end

      # The reset only cancels sign-ins that no request has used yet. After a request the user is in the session
      # cookie, so the next request has to log them out; a sign-in before that request still wins.
      def catalyst_sign_out
        @catalyst_signed_in_user = nil
        Warden.test_reset!
        logout
      end

      # Every request a helper makes goes through here. A request that ends in an exception (a record
      # outside the policy scope is a 404) never stores the session, so the next one would arrive signed out.
      def catalyst_request(verb, path, **options)
        user = @catalyst_signed_in_user
        login_as(user, scope: Catalyst::Testing.warden_scope(user)) if user
        public_send(verb, path, **options)
      end

      # Opens the index as the signed-in user, or as the user given in as:, and returns what it lists.
      def catalyst_index(model, as: nil, **options)
        catalyst_sign_in(as) if as
        catalyst_visit_index(IndexRequest.new(model, **options))
        IndexPage.new(Dsl.model(model), response)
      end

      # Submits a custom action for a record, or for a model when the action is a collection action.
      def catalyst_run(target, action_name, params: {})
        catalyst_submit(ActionRequest.custom(target, action_name, params:))
      end

      def catalyst_run_bulk(model, action_name, records, params: {})
        catalyst_submit(ActionRequest.bulk(model, action_name, records, params:))
      end

      # Submits an action the way a user would, with its form filled in from what the page offers. Pass records: for a
      # bulk action. Raises when a required field has nothing to fill it with.
      def catalyst_press(target, action_name, records: nil)
        action_request = records ? ActionRequest.bulk(target, action_name, records) : ActionRequest.custom(target, action_name)
        params = action_request.params
        params = params.merge(catalyst_filled_form(action_request, records)) if action_request.form?
        catalyst_submit(action_request, params:)
      end

      # Opens an action's modal, or its form page, without submitting it.
      def catalyst_open(target, action_name)
        action_request = ActionRequest.custom(target, action_name)
        if action_request.form_page?
          catalyst_request(:get, Paths.action(action_request.ct_model, action_request.action, action_request.record))
        else
          catalyst_request(:get, action_request.modal_path, headers: TURBO_STREAM_HEADERS)
        end
        ActionModal.new(action_request.ct_model, action_request.action, response)
      end

      # The names of the edit, destroy and custom actions the index row and the show page offer for a record.
      def catalyst_offered_actions(record, as: nil)
        catalyst_sign_in(as) if as
        ct_model = Dsl.model(record)
        catalyst_request(:get, Paths.row_actions(ct_model, record), headers: TURBO_STREAM_HEADERS)
        bodies = [response.successful? ? response.body : ""]
        if (show = ct_model.find_action("show"))
          catalyst_request(:get, Paths.action(ct_model, show, record))
          bodies << (response.successful? ? response.body : "")
        end
        OfferedActions.new(ct_model, record, bodies).names
      rescue ActiveRecord::RecordNotFound
        []
      end

      # Makes the action's request as the signed-in user, or as the user given in as:, and returns :allowed,
      # :denied (sent to the access-denied page, or a 403), :not_found (outside the user's policy scope),
      # :unauthenticated (nobody is signed in) or :error (the action raised, rendered as a 5xx response).
      def catalyst_access(target, action_name, record = nil, as: nil)
        catalyst_sign_in(as) if as
        probe = AccessProbe.new(target, action_name, record)
        catalyst_request(probe.verb, probe.path, params: probe.params, headers: probe.headers)
        return :denied if Paths.denied?(response)
        return :unauthenticated if Catalyst::Testing.sign_in_redirect?(response)

        return :not_found if response.not_found?

        response.server_error? ? :error : :allowed
      rescue ActiveRecord::RecordNotFound
        :not_found
      end

      # Submits the new form with these attributes, named as the form fields in ct_new.
      def catalyst_create(model, attributes = {})
        form = FormRequest.new(model, :new, attributes)
        klass = form.ct_model.ar_model
        known_ids = klass.unscoped.ids
        catalyst_request(form.verb, form.path, params: form.params)
        created_id = (klass.unscoped.ids - known_ids).first
        FormResult.new(form.ct_model, form.submit_action, response, created_id && klass.unscoped.find(created_id))
      end

      # Submits the record's edit form with these attributes, named as the form fields in ct_edit.
      def catalyst_update(record, attributes = {})
        form = FormRequest.new(record, :edit, attributes)
        catalyst_request(form.verb, form.path, params: form.params)
        FormResult.new(form.ct_model, form.submit_action, response, record.class.unscoped.find_by(id: record.id))
      end

      # Opens the new form of a model or the edit form of a record, to check which fields it renders.
      # params: are query params, such as the associated_id and associated_class of a form opened from a tab.
      def catalyst_form(target, action_name = nil, as: nil, params: {})
        catalyst_sign_in(as) if as
        ct_model = Dsl.model(target)
        action = Dsl.action(ct_model, action_name || (target.is_a?(ActiveRecord::Base) ? :edit : :new))
        unless %w[new edit].include?(action.name)
          raise ArgumentError, "catalyst_form opens the new and edit forms; use catalyst_open for the form of action :#{action.name}"
        end

        catalyst_request(:get, Paths.action(ct_model, action, target.is_a?(ActiveRecord::Base) ? target : nil), params:)
        FormPage.new(ct_model, action, response)
      end

      # Opens a record's show page, or one of its tabs, as the signed-in user or the user given in as:.
      def catalyst_show(record, tab: nil, as: nil)
        catalyst_sign_in(as) if as
        ct_model = Dsl.model(record)
        page = ShowPage.new(ct_model, record, nil)
        tab_action = ct_model.find_action(page.declared_tab!(tab)) if tab && tab.to_s != "show"
        path = Paths.action(ct_model, tab_action || Dsl.action(ct_model, :show), record)
        catalyst_request(:get, path)
        follow_filter_redirects!(path)
        ShowPage.new(ct_model, record, response, tab_action:)
      end

      def catalyst_path(model, action_name, record = nil)
        ct_model = Dsl.model(model)
        Paths.action(ct_model, Dsl.action(ct_model, action_name), record)
      end

      private

      def catalyst_visit_index(index)
        catalyst_request(:get, index.path, params: index.params)
        follow_filter_redirects!(index.path)
      end

      # An index or tab with default filters redirects to itself with the filters in the URL. A redirect to
      # the sign-in page means the session was lost, which an empty page would hide, so it raises.
      def follow_filter_redirects!(requested_path)
        2.times { follow_redirect! if response.redirect? && response.location.exclude?(Paths.access_denied) && !Catalyst::Testing.sign_in_redirect?(response) }
        return unless Catalyst::Testing.sign_in_redirect?(response)

        raise Catalyst::Error, "#{requested_path} redirected to the sign-in page: nobody is signed in. Call catalyst_sign_in first, or pass as:"
      end

      # The index page holds the forms of bulk and collection actions; a member action has a modal of its own.
      def catalyst_visit_form(action_request, records)
        if records || (action_request.record.nil? && !action_request.form_page?)
          catalyst_visit_index(IndexRequest.new(action_request.ct_model, default_filters: false))
        else
          catalyst_open(action_request.record || action_request.ct_model, action_request.action.name)
        end
      end

      def catalyst_filled_form(action_request, records)
        catalyst_visit_form(action_request, records)
        form = ActionForm.new(response.body, action_request.path) do |url, params|
          catalyst_request(:get, url, params:)
          response.successful? ? response.parsed_body : []
        end
        raise UnfilledForm, "its form was not found on the page" unless form.found?
        raise UnfilledForm, "nothing to fill in for #{form.unfilled.join(", ")}" if form.unfilled.any?

        form.params
      end

      def catalyst_submit(action_request, params: action_request.params)
        queries = []
        events = catalyst_payloads(Catalyst::ACTION_NOTIFICATION) do
          queries = catalyst_payloads("sql.active_record") do
            catalyst_request(action_request.verb, action_request.path, params:, headers: action_request.headers)
          end
        end
        failed_queries = queries.filter_map { |query| query[:exception_object] }
        ActionResult.new(action_request.ct_model, action_request.action, events.last, response, failed_queries:)
      end

      # What Rails announced under this name while the block ran.
      def catalyst_payloads(name, &)
        payloads = []
        ActiveSupport::Notifications.subscribed(->(*, payload) { payloads << payload }, name, &)
        payloads
      end
    end
  end
end
