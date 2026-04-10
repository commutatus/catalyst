require 'json'
require 'net/http'
require 'uri'
require 'base64'

module BridgeSync
  extend ActiveSupport::Concern
  included do
    after_commit :sync_ticket, if: :should_sync_ticket?
    after_create_commit :sync_comment, if: :should_sync_comment?

    attr_accessor :skip_bridge_sync
  end

  class_methods do
    def make_request(url, request_type, payload)
      uri = URI.parse(url)

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == 'https')

      request = case request_type
                when 'POST'
                  Net::HTTP::Post.new(uri.request_uri, { 'Content-Type' => 'application/json' })
                when 'GET'
                  Net::HTTP::Get.new(uri.request_uri, { 'Content-Type' => 'application/json' })
                else
                  raise "Unsupported request type: #{request_type}"
                end
      request.body = payload.to_json

      response = http.request(request)

      begin
        JSON.parse(response.body)
      rescue StandardError
        {}
      end
    end
  end

  def should_sync_ticket?
    return false if CmAdmin.bridge_platform?
    return false if skip_bridge_sync

    self.class.name == 'CmSupportTicket'
  end

  def should_sync_comment?
    return false if skip_bridge_sync == true

    self.class.name == 'CmComment' && commentable_type == 'CmSupportTicket'
  end

  def sync_ticket
    BridgeTicketSyncJob.perform_later(self)
  end

  def sync_comment
    BridgeCommentSyncJob.perform_later(self)
  end

  def sync_to_bridge(url_path, request_payload)
    response_json = self.class.make_request(host_url + url_path, 'POST', request_payload)

    raise "Sync failed: empty response for #{request_payload}" if response_json.blank?
    raise "Sync failed for ticket #{response_json['errors']}" if response_json['errors'].present?

    return unless self.class.name == 'CmSupportTicket'

    bridge_ticket_id = response_json['id'] || response_json.dig('data', 'id')
    raise "Sync failed for missing ticket #{request_payload}" if bridge_ticket_id.blank?

    update_column(:cm_bridge_ticket_id, bridge_ticket_id)
  end

  def sync_from_bridge(url_path, request_payload)
    response_json = self.class.make_request(host_url + url_path, 'POST', request_payload)
    raise "Sync failed: #{response_json['errors']}" if response_json.blank? || response_json['errors'].present?
  end

  private

  def installation
    if respond_to?(:cm_admin_installation)
      cm_admin_installation
    elsif respond_to?(:commentable)
      commentable&.cm_admin_installation
    end
  end

  def host_url
    if installation
      installation&.project_url.to_s
    else
      Rails.application.credentials.dig(:cm_admin, :bridge_app_url)
    end
  end
end
