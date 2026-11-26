class Catalyst::OauthToken < ApplicationRecord
  self.table_name = "ct_oauth_tokens"

  ACCESS_TOKEN_TTL = 1.hour
  REFRESH_TOKEN_TTL = 30.days

  belongs_to :cm_oauth_client, class_name: "Catalyst::OauthClient", foreign_key: :ct_oauth_client_id
  belongs_to :cm_oauth_grant, class_name: "Catalyst::OauthGrant", foreign_key: :ct_oauth_grant_id
  belongs_to :user, class_name: Catalyst.config.user_class.to_s

  scope :live, -> { where(revoked_at: nil) }

  attr_reader :access_token, :refresh_token

  def self.issue!(grant)
    access_token = Catalyst::Mcp::Oauth.generate_secret("cmoa")
    refresh_token = Catalyst::Mcp::Oauth.generate_secret("cmor")
    token = create!(
      cm_oauth_client: grant.cm_oauth_client, cm_oauth_grant: grant, user: grant.user,
      resource: grant.resource, scope: grant.scope,
      access_token_digest: Catalyst::Mcp::Oauth.digest(access_token),
      refresh_token_digest: Catalyst::Mcp::Oauth.digest(refresh_token),
      access_expires_at: ACCESS_TOKEN_TTL.from_now, refresh_expires_at: REFRESH_TOKEN_TTL.from_now
    )
    token.instance_variable_set(:@access_token, access_token)
    token.instance_variable_set(:@refresh_token, refresh_token)
    token
  end

  def self.find_live_access_token(token)
    return if token.blank?

    live.where(access_expires_at: Time.current..).find_by(access_token_digest: Catalyst::Mcp::Oauth.digest(token))
  end

  def self.find_by_refresh_token(token)
    find_by(refresh_token_digest: Catalyst::Mcp::Oauth.digest(token)) if token.present?
  end

  def self.find_by_any_token(token)
    return if token.blank?

    digest = Catalyst::Mcp::Oauth.digest(token)
    find_by(access_token_digest: digest) || find_by(refresh_token_digest: digest)
  end

  def refresh_expired?
    refresh_expires_at <= Time.current
  end

  def revoked?
    revoked_at.present?
  end

  def revoke!
    self.class.where(id:, revoked_at: nil).update_all(revoked_at: Time.current, updated_at: Time.current) == 1
  end

  def token_response
    {
      access_token:, token_type: "Bearer", expires_in: ACCESS_TOKEN_TTL.to_i,
      refresh_token:, scope:
    }.compact
  end
end
