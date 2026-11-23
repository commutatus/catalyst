class Catalyst::OauthClient < ApplicationRecord
  self.table_name = "cm_oauth_clients"

  MAX_REDIRECT_URIS = 10
  MAX_URI_LENGTH = 2000
  LOOPBACK_HOSTS = %w[localhost 127.0.0.1 [::1]].freeze

  has_many :cm_oauth_grants, dependent: :destroy, class_name: "Catalyst::OauthGrant", foreign_key: :cm_oauth_client_id
  has_many :cm_oauth_tokens, dependent: :destroy, class_name: "Catalyst::OauthToken", foreign_key: :cm_oauth_client_id

  validates :client_id, presence: true, uniqueness: true
  validates :client_name, length: {maximum: 255}
  validate :redirect_uris_are_valid

  before_validation :generate_client_id, on: :create

  def self.find_or_refresh_from_metadata(url)
    client = find_by(client_id: url)
    return [client, nil] if client&.metadata_fresh?

    result = Catalyst::Oauth::ClientMetadataFetcher.call(url)
    return [nil, result.error] unless result.success?

    client ||= new(client_id: url)
    client.assign_attributes(**result.metadata, metadata_fetched_at: Time.current,
      metadata_expires_at: result.expires_in.from_now)
    return [nil, "The client metadata document is not valid: #{client.errors.full_messages.to_sentence}."] unless client.save

    [client, nil]
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def metadata_document? = metadata_fetched_at.present?

  def metadata_fresh? = metadata_expires_at.present? && metadata_expires_at.future?

  def metadata_host = (URI.parse(client_id).host if metadata_document?)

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
