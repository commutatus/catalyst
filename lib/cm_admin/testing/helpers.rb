require "cm_admin/testing/dsl"
require "cm_admin/testing/paths"
require "cm_admin/testing/roles"
require "cm_admin/testing/index_request"
require "cm_admin/testing/index_page"
require "cm_admin/testing/action_request"
require "cm_admin/testing/action_result"
require "cm_admin/testing/action_modal"
require "cm_admin/testing/offered_actions"
require "cm_admin/testing/access_probe"

module CmAdmin
  module Testing
    # Plain methods with no RSpec dependency, so the same module can back other test frameworks.
    module Helpers
      include Warden::Test::Helpers

      TURBO_STREAM_HEADERS = {"Accept" => "text/vnd.turbo-stream.html"}.freeze

      # No keyword arguments here: Ruby would read `Invoice => %i[index]` as keywords.
      def cm_admin_role(permissions = {})
        Roles.build(permissions)
      end

      # Signs in the given user, or a new one. Without a role, the new user's role has every permission the
      # permissions screen could grant (all actions, `all` scope); `display_if` and `override_policy` still apply.
      def cm_admin_sign_in(user = nil, role: nil)
        user ||= CmAdmin::Testing.create_user(cm_role: role || CmAdmin::Testing.full_access_role)
        if role && user.cm_role != role
          user.cm_role = role
          # Only the role changes here, so the host app's other validations (a password still in memory, say) must not get in the way.
          user.save!(validate: false)
        end
        @cm_admin_signed_in_user = user
        login_as(user, scope: CmAdmin::Testing.warden_scope(user))
        user
      end

      # Every request a helper makes goes through here. A request that ends in an exception (a record
      # outside the policy scope is a 404) never stores the session, so the next one would arrive signed out.
      def cm_admin_request(verb, path, **options)
        user = @cm_admin_signed_in_user
        login_as(user, scope: CmAdmin::Testing.warden_scope(user)) if user
        public_send(verb, path, **options)
      end

      # Opens the index as the signed-in user, or as the user given in as:, and returns what it lists.
      def cm_admin_index(model, as: nil, **options)
        cm_admin_sign_in(as) if as
        index = IndexRequest.new(model, **options)
        cm_admin_request(:get, index.path, params: index.params)
        # An index with default filters redirects to itself with the filters in the URL.
        2.times { follow_redirect! if response.redirect? && response.location.exclude?(Paths.access_denied) }
        IndexPage.new(Dsl.model(model), response)
      end

      # Submits a custom action for a record, or for a model when the action is a collection action.
      def cm_admin_run(target, action_name, params: {})
        cm_admin_submit(ActionRequest.custom(target, action_name, params:))
      end

      def cm_admin_run_bulk(model, action_name, records, params: {})
        cm_admin_submit(ActionRequest.bulk(model, action_name, records, params:))
      end

      # Opens an action's modal, or its form page, without submitting it.
      def cm_admin_open(target, action_name)
        action_request = ActionRequest.custom(target, action_name)
        if action_request.form_page?
          cm_admin_request(:get, Paths.action(action_request.cm_model, action_request.action, action_request.record))
        else
          cm_admin_request(:get, action_request.modal_path, headers: TURBO_STREAM_HEADERS)
        end
        ActionModal.new(action_request.cm_model, action_request.action, response)
      end

      # The names of the edit, destroy and custom actions the index row and the show page offer for a record.
      def cm_admin_offered_actions(record, as: nil)
        cm_admin_sign_in(as) if as
        cm_model = Dsl.model(record)
        cm_admin_request(:get, Paths.row_actions(cm_model, record), headers: TURBO_STREAM_HEADERS)
        bodies = [response.successful? ? response.body : ""]
        if (show = cm_model.find_action("show"))
          cm_admin_request(:get, Paths.action(cm_model, show, record))
          bodies << (response.successful? ? response.body : "")
        end
        OfferedActions.new(cm_model, record, bodies).names
      rescue ActiveRecord::RecordNotFound
        []
      end

      # Makes the action's request as the signed-in user, or as the user given in as:, and returns :allowed,
      # :denied (sent to the access-denied page), :not_found (outside the user's policy scope) or
      # :unauthenticated (nobody is signed in).
      def cm_admin_access(target, action_name, record = nil, as: nil)
        cm_admin_sign_in(as) if as
        probe = AccessProbe.new(target, action_name, record)
        cm_admin_request(probe.verb, probe.path, params: probe.params, headers: probe.headers)
        return :denied if response.redirect? && response.location.to_s.include?(Paths.access_denied)
        return :unauthenticated if CmAdmin::Testing.sign_in_redirect?(response)

        response.not_found? ? :not_found : :allowed
      rescue ActiveRecord::RecordNotFound
        :not_found
      end

      def cm_admin_path(model, action_name, record = nil)
        cm_model = Dsl.model(model)
        Paths.action(cm_model, Dsl.action(cm_model, action_name), record)
      end

      private

      def cm_admin_submit(action_request)
        events = []
        subscriber = ActiveSupport::Notifications.subscribe(CmAdmin::ACTION_NOTIFICATION) { |*, payload| events << payload }
        cm_admin_request(action_request.verb, action_request.path, params: action_request.params, headers: action_request.headers)
        ActionResult.new(action_request.cm_model, action_request.action, events.last, response)
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end
    end
  end
end
