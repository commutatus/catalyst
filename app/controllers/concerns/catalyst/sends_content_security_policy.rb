module Catalyst
  # Sends Catalyst's Content-Security-Policy, unless the host app already set its own.
  module SendsContentSecurityPolicy
    extend ActiveSupport::Concern

    # Turbo keeps the first page's policy while it swaps in later pages, so the nonce has to stay the
    # same for the whole session.
    NONCE_GENERATOR = ->(request) { request.session[:catalyst_csp_nonce] ||= SecureRandom.base64(16) }

    included do
      prepend_before_action :set_catalyst_content_security_policy
    end

    private

    def set_catalyst_content_security_policy
      mode = Catalyst.config.content_security_policy_mode
      return if mode == :off || request.content_security_policy

      request.content_security_policy = Catalyst::ContentSecurityPolicy.build
      request.content_security_policy_report_only = mode == :report_only
      request.content_security_policy_nonce_generator ||= NONCE_GENERATOR
      # A nonce in style-src would make browsers ignore 'unsafe-inline', which inline styles need.
      request.content_security_policy_nonce_directives = %w[script-src]
    end
  end
end
