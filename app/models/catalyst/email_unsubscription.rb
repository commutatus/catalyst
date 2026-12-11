class Catalyst::EmailUnsubscription < ApplicationRecord
  self.table_name = "ct_email_unsubscriptions"

  TOKEN_PURPOSE = :email_unsubscribe

  PURPOSES = {transactional: "transactional", marketing: "marketing"}.freeze
  UNSUBSCRIBABLE_PURPOSES = %w[marketing].freeze
  PURPOSE_LABELS = {transactional: "Transactional emails", marketing: "Marketing emails"}.freeze

  enum :status, {unsubscribed: 0, resubscribed: 1}
  enum :email_purpose, PURPOSES, default: :transactional

  include Catalyst::Admin::EmailUnsubscription

  belongs_to :ct_email_log, class_name: "Catalyst::EmailLog", optional: true
  belongs_to :resubscribed_by, class_name: Catalyst.config.user_class.to_s, optional: true

  normalizes :email, with: ->(email) { email.to_s.strip.downcase }

  validates :email, :email_purpose, presence: true
  validates :email, uniqueness: {scope: :email_purpose}

  scope :search_across, ->(query) { where("email ILIKE :q", q: "%#{sanitize_sql_like(query.to_s)}%") }

  class << self
    def unsubscribable_purpose?(email_purpose)
      email_purpose.to_s.in?(UNSUBSCRIBABLE_PURPOSES)
    end

    def purpose_label(email_purpose)
      PURPOSE_LABELS.fetch(email_purpose.to_s.to_sym, email_purpose.to_s.humanize)
    end

    def unsubscribed_from?(email:, email_purpose:)
      unsubscribed.exists?(email:, email_purpose:)
    end

    def unsubscribe!(email:, email_purpose:, email_log_id: nil)
      record = find_or_initialize_by(email:, email_purpose:)
      return record if record.persisted? && record.unsubscribed?

      record.update!(status: :unsubscribed, unsubscribed_at: Time.current, resubscribed_at: nil,
        resubscribed_by_id: nil, ct_email_log_id: email_log_id)
      record
    rescue ActiveRecord::RecordNotUnique
      find_by!(email:, email_purpose:)
    end

    # Signed and without expiry, so the link in an old email keeps working.
    def token_for(email:, email_purpose:, email_log_id: nil)
      verifier.generate({"email" => email.to_s.strip.downcase, "email_purpose" => email_purpose.to_s, "email_log_id" => email_log_id},
        purpose: TOKEN_PURPOSE)
    end

    def decode_token(token)
      return if token.blank?

      payload = verifier.verified(token.to_s, purpose: TOKEN_PURPOSE)
      payload if payload.is_a?(Hash) && payload["email"].present? && payload["email_purpose"].present?
    end

    def unsubscribe_url(email:, email_purpose:, email_log_id: nil)
      base_url = (Catalyst.config.email_unsubscribe_base_url.presence || Rails.application.credentials[:be_url]).to_s
      if base_url.blank?
        raise ArgumentError, "Set config.email_unsubscribe_base_url or credentials[:be_url] to send emails tagged #{email_purpose}."
      end

      path = Catalyst::Engine.routes.url_helpers.email_unsubscribe_path(token: token_for(email:, email_purpose:, email_log_id:))
      "#{base_url.chomp("/")}#{path}"
    end

    private

    def verifier
      Rails.application.message_verifier("catalyst/email_unsubscribe")
    end
  end

  def purpose_label
    self.class.purpose_label(email_purpose)
  end

  def ct_display_name
    "#{email} (#{purpose_label})"
  end

  def resubscribe!(by: nil)
    update!(status: :resubscribed, resubscribed_at: Time.current, resubscribed_by: by)
  end
end
