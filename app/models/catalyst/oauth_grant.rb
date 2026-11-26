class Catalyst::OauthGrant < ApplicationRecord
  self.table_name = "ct_oauth_grants"

  CODE_TTL = 1.minute

  belongs_to :cm_oauth_client, class_name: "Catalyst::OauthClient", foreign_key: :ct_oauth_client_id
  belongs_to :user, class_name: Catalyst.config.user_class.to_s
  has_many :cm_oauth_tokens, dependent: :destroy, class_name: "Catalyst::OauthToken", foreign_key: :ct_oauth_grant_id

  validates :code_digest, :redirect_uri, :code_challenge, :resource, :expires_at, presence: true

  attr_reader :code

  def self.issue!(**attributes)
    code = Catalyst::Mcp::Oauth.generate_secret("cmoc")
    create!(**attributes, code_digest: Catalyst::Mcp::Oauth.digest(code), expires_at: CODE_TTL.from_now)
      .tap { |grant| grant.instance_variable_set(:@code, code) }
  end

  def self.find_by_code(code)
    find_by(code_digest: Catalyst::Mcp::Oauth.digest(code)) if code.present?
  end

  def expired?
    expires_at <= Time.current
  end

  def redeem!
    self.class.where(id:, used_at: nil).update_all(used_at: Time.current, updated_at: Time.current) == 1
  end

  def pkce_verified?(code_verifier)
    return false unless code_verifier.is_a?(String) && code_verifier.match?(/\A[A-Za-z0-9\-._~]{43,128}\z/)

    expected = Base64.urlsafe_encode64(Digest::SHA256.digest(code_verifier), padding: false)
    ActiveSupport::SecurityUtils.secure_compare(expected, code_challenge)
  end

  def revoke_tokens!
    cm_oauth_tokens.live.update_all(revoked_at: Time.current, updated_at: Time.current)
  end
end
