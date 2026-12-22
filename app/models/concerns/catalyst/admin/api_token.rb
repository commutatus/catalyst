module Catalyst
  module Admin::ApiToken
    extend ActiveSupport::Concern

    NAME_HELPER_TEXT = "Provide a name to identify the purpose or usage of this API token (e.g., Production API, Staging API, Claude Connector).".freeze
    STATUS_TAG_COLOR = {live: "ct-badge-green", expired: "ct-badge-red"}.freeze

    class_methods do
      # A token acts as its owner, so neither the owner, the type nor the value may come from the request.
      # The model fills in the digest and prefix when it generates the token.
      def ct_server_attributes
        {user_id: ::Current.user&.id, token_type: "pat", token_digest: nil, token_prefix: nil}
      end
    end

    included do
      catalyst do
        icon_name "fa fa-key"
        display_name "API Tokens"
        actions except: %i[mentions]
        policy_scopes [
          {scope_name: "user_only", display_name: "User Only"},
          {scope_name: "pat", display_name: "PAT Only"}
        ]

        index page_title: "API Tokens" do
          filter %i[name], :search, placeholder: "Search by Name"

          column :name
          column :token_prefix
          column :token_type_display, header: "Token Type"
          column :status, field_type: :badge, badge_class: Catalyst::Admin::ApiToken::STATUS_TAG_COLOR
          column :full_name, field_type: :association, association_name: "user",
            association_type: "belongs_to", header: "User Name", export_method: :user_full_name
          column :expires_at, field_type: :datetime
          column :created_at, field_type: :datetime
        end

        show page_title: :ct_display_name do
          tab :profile, "" do
            custom_action name: "mark_expired", display_name: "Expire", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-triangle-exclamation", path: ":id/mark_expired", display_type: :modal,
              display_if: lambda(&:live?),
              modal_configuration: {title: "Expire Token",
                                    confirmation_text: "Expire Token"} do
              api_token = ::Catalyst::ApiToken.find(params[:id])
              api_token.update!(expires_at: Time.current)
              api_token
            end
            @action.alert_box body: "Manually expiring this token will affect active connections. The token can be re-enabled by editing it and setting a future expiry date.",
              type: :warning

            section "Token Details" do
              field :id
              field :name
              field :token_prefix
              field :status, field_type: :badge, badge_class: Catalyst::Admin::ApiToken::STATUS_TAG_COLOR
              field :token_type_display, label: "Token Type"
              field :full_name, field_type: :association, association_name: "user",
                association_type: "belongs_to", label: "User Name"
              field :expires_at, field_type: :datetime
              field :created_at, field_type: :datetime
            end
          end
        end

        new page_title: "Add API Token", page_description: "The token acts as you, with your permissions. It is shown only once, after you save." do
          section "Token Details" do
            form_field :name, input_type: :string, is_required: true, html_attrs: {maxlength: 100},
              helper_text: Catalyst::Admin::ApiToken::NAME_HELPER_TEXT
            form_field :expires_at, input_type: :datetime, helper_text: "Defaults to 2 hours from now."
          end
        end

        edit page_title: "Edit API Token", page_description: "Enter all details to edit API Token" do
          section "Token Details" do
            form_field :name, input_type: :string, is_required: true, html_attrs: {maxlength: 100},
              helper_text: Catalyst::Admin::ApiToken::NAME_HELPER_TEXT
            form_field :expires_at, input_type: :datetime,
              helper_text: "Set a new expiry date to extend or rotate the token validity."
          end
        end
      end
    end

    def ct_created_notice
      return if token.blank?

      {
        header: "Copy your API token now",
        body: ERB::Util.html_escape("It won't be shown again. ") + "<code class='user-select-all text-break'>".html_safe + token + "</code>".html_safe,
        icon: "fa fa-key"
      }
    end
  end
end
