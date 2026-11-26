require "catalyst/testing/dsl"
require "catalyst/testing/paths"
require "catalyst/testing/roles"
require "catalyst/testing/index_request"
require "catalyst/testing/index_page"
require "catalyst/testing/action_request"
require "catalyst/testing/action_result"
require "catalyst/testing/action_modal"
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

      TURBO_STREAM_HEADERS = {"Accept" => "text/vnd.turbo-stream.html"}.freeze

      # No keyword arguments here: Ruby would read `Invoice => %i[index]` as keywords.
      def catalyst_role(permissions = {})
        Roles.build(permissions)
      end

      # Signs in the given user, or a new one. Without a role, the new user's role has every permission the
      # permissions screen could grant (all actions, `all` scope); `display_if` and `override_policy` still apply.
      def catalyst_sign_in(user = nil, role: nil)
        user ||= Catalyst::Testing.create_user(cm_role: role || Catalyst::Testing.full_access_role)
        if role && user.cm_role != role
          user.cm_role = role
          # Only the role changes here, so the host app's other validations (a password still in memory, say) must not get in the way.
          user.save!(validate: false)
        end
        @catalyst_signed_in_user = user
        login_as(user, scope: Catalyst::Testing.warden_scope(user))
        user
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
        index = IndexRequest.new(model, **options)
        catalyst_request(:get, index.path, params: index.params)
        # An index with default filters redirects to itself with the filters in the URL.
        2.times { follow_redirect! if response.redirect? && response.location.exclude?(Paths.access_denied) }
        IndexPage.new(Dsl.model(model), response)
      end

      # Submits a custom action for a record, or for a model when the action is a collection action.
      def catalyst_run(target, action_name, params: {})
        catalyst_submit(ActionRequest.custom(target, action_name, params:))
      end

      def catalyst_run_bulk(model, action_name, records, params: {})
        catalyst_submit(ActionRequest.bulk(model, action_name, records, params:))
      end

      # Opens an action's modal, or its form page, without submitting it.
      def catalyst_open(target, action_name)
        action_request = ActionRequest.custom(target, action_name)
        if action_request.form_page?
          catalyst_request(:get, Paths.action(action_request.cm_model, action_request.action, action_request.record))
        else
          catalyst_request(:get, action_request.modal_path, headers: TURBO_STREAM_HEADERS)
        end
        ActionModal.new(action_request.cm_model, action_request.action, response)
      end

      # The names of the edit, destroy and custom actions the index row and the show page offer for a record.
      def catalyst_offered_actions(record, as: nil)
        catalyst_sign_in(as) if as
        cm_model = Dsl.model(record)
        catalyst_request(:get, Paths.row_actions(cm_model, record), headers: TURBO_STREAM_HEADERS)
        bodies = [response.successful? ? response.body : ""]
        if (show = cm_model.find_action("show"))
          catalyst_request(:get, Paths.action(cm_model, show, record))
          bodies << (response.successful? ? response.body : "")
        end
        OfferedActions.new(cm_model, record, bodies).names
      rescue ActiveRecord::RecordNotFound
        []
      end

      # Makes the action's request as the signed-in user, or as the user given in as:, and returns :allowed,
      # :denied (sent to the access-denied page), :not_found (outside the user's policy scope) or
      # :unauthenticated (nobody is signed in).
      def catalyst_access(target, action_name, record = nil, as: nil)
        catalyst_sign_in(as) if as
        probe = AccessProbe.new(target, action_name, record)
        catalyst_request(probe.verb, probe.path, params: probe.params, headers: probe.headers)
        return :denied if response.redirect? && response.location.to_s.include?(Paths.access_denied)
        return :unauthenticated if Catalyst::Testing.sign_in_redirect?(response)

        response.not_found? ? :not_found : :allowed
      rescue ActiveRecord::RecordNotFound
        :not_found
      end

      # Submits the new form with these attributes, named as the form fields in cm_new.
      def catalyst_create(model, attributes = {})
        form = FormRequest.new(model, :new, attributes)
        klass = form.cm_model.ar_model
        known_ids = klass.unscoped.ids
        catalyst_request(form.verb, form.path, params: form.params)
        created_id = (klass.unscoped.ids - known_ids).first
        FormResult.new(form.cm_model, form.submit_action, response, created_id && klass.unscoped.find(created_id))
      end

      # Submits the record's edit form with these attributes, named as the form fields in cm_edit.
      def catalyst_update(record, attributes = {})
        form = FormRequest.new(record, :edit, attributes)
        catalyst_request(form.verb, form.path, params: form.params)
        FormResult.new(form.cm_model, form.submit_action, response, record.class.unscoped.find_by(id: record.id))
      end

      # Opens the new form of a model or the edit form of a record, to check which fields it renders.
      # params: are query params, such as the associated_id and associated_class of a form opened from a tab.
      def catalyst_form(target, action_name = nil, as: nil, params: {})
        catalyst_sign_in(as) if as
        cm_model = Dsl.model(target)
        action = Dsl.action(cm_model, action_name || (target.is_a?(ActiveRecord::Base) ? :edit : :new))
        unless %w[new edit].include?(action.name)
          raise ArgumentError, "catalyst_form opens the new and edit forms; use catalyst_open for the form of action :#{action.name}"
        end

        catalyst_request(:get, Paths.action(cm_model, action, target.is_a?(ActiveRecord::Base) ? target : nil), params:)
        FormPage.new(cm_model, action, response)
      end

      # Opens a record's show page, or one of its tabs, as the signed-in user or the user given in as:.
      def catalyst_show(record, tab: nil, as: nil)
        catalyst_sign_in(as) if as
        cm_model = Dsl.model(record)
        page = ShowPage.new(cm_model, record, nil)
        tab_action = cm_model.find_action(page.declared_tab!(tab)) if tab && tab.to_s != "show"
        catalyst_request(:get, Paths.action(cm_model, tab_action || Dsl.action(cm_model, :show), record))
        # A tab whose associated index has default filters redirects to itself with the filters in the URL.
        2.times { follow_redirect! if response.redirect? && response.location.exclude?(Paths.access_denied) }
        ShowPage.new(cm_model, record, response, tab_action:)
      end

      def catalyst_path(model, action_name, record = nil)
        cm_model = Dsl.model(model)
        Paths.action(cm_model, Dsl.action(cm_model, action_name), record)
      end

      private

      def catalyst_submit(action_request)
        events = []
        subscriber = ActiveSupport::Notifications.subscribe(Catalyst::ACTION_NOTIFICATION) { |*, payload| events << payload }
        catalyst_request(action_request.verb, action_request.path, params: action_request.params, headers: action_request.headers)
        ActionResult.new(action_request.cm_model, action_request.action, events.last, response)
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end
    end
  end
end
