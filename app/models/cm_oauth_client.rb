class CmOauthClient < ApplicationRecord
  MAX_REDIRECT_URIS = 10
  MAX_URI_LENGTH = 2000
  LOOPBACK_HOSTS = %w[localhost 127.0.0.1 [::1]].freeze

  has_many :cm_oauth_grants, dependent: :destroy
  has_many :cm_oauth_tokens, dependent: :destroy

  validates :client_id, presence: true, uniqueness: true
  validates :client_name, length: {maximum: 255}
  validate :redirect_uris_are_valid

  before_validation :generate_client_id, on: :create

  # Loopback redirects (RFC 8252 section 7.3) are matched with the port ignored,
  # because native clients such as Claude Code listen on an ephemeral port.
  def redirect_uri_allowed?(candidate)
    candidate_uri = self.class.parse_uri(candidate)
    return false unless candidate_uri

    redirect_uris.any? do |registered|
      next true if registered == candidate

      registered_uri = self.class.parse_uri(registered)
      registered_uri && self.class.loopback?(registered_uri) &&
        same_ignoring_port?(registered_uri, candidate_uri)
    end
  end

  def self.parse_uri(value)
    return unless value.is_a?(String) && value.length <= MAX_URI_LENGTH

    uri = URI.parse(value)
    uri if uri.is_a?(URI::HTTP) && uri.host.present? && uri.fragment.nil?
  rescue URI::InvalidURIError
    nil
  end

  def self.loopback?(uri)
    uri.scheme == "http" && LOOPBACK_HOSTS.include?(uri.host)
  end

  private

  def same_ignoring_port?(registered, candidate)
    candidate.scheme == registered.scheme && candidate.host == registered.host &&
      candidate.path == registered.path && candidate.query == registered.query
  end

  def generate_client_id
    self.client_id ||= SecureRandom.uuid
  end

  def redirect_uris_are_valid
    uris = Array(redirect_uris)
    return errors.add(:redirect_uris, "must contain at least one URI") if uris.empty?
    return errors.add(:redirect_uris, "must contain at most #{MAX_REDIRECT_URIS} URIs") if uris.size > MAX_REDIRECT_URIS

    uris.each do |value|
      uri = self.class.parse_uri(value)
      next if uri && (uri.scheme == "https" || self.class.loopback?(uri))

      errors.add(:redirect_uris, "#{value.to_s.truncate(100)} must be an https or loopback http URI")
    end
  end
end
