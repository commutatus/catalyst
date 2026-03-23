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

    def self.bridge_platform?
      Rails.application.name.include?('bridge')
    end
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

      return unless response.is_a?(Net::HTTPSuccess)

      begin
        JSON.parse(response.body)
      rescue StandardError
        {}
      end
    end
  end

  def should_sync_ticket?
    return false if self.class.bridge_platform?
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
    bridge_ticket_id = response_json['id'] || response_json.dig('data', 'id')
    return if bridge_ticket_id.blank?

    update_column(:cm_bridge_ticket_id, bridge_ticket_id)
  rescue StandardError => e
    Rails.logger.error("BridgeSync sync_to_bridge failed for #{self.class.name}##{id}: #{e.class} - #{e.message}")
  end

  def sync_from_bridge(url_path, request_payload)
    response_json = self.class.make_request(host_url + url_path, 'POST', request_payload)
    bridge_ticket_id = response_json['id'] || response_json.dig('data', 'id')
    return if bridge_ticket_id.blank?

    update_column(:cm_bridge_ticket_id, bridge_ticket_id)
  rescue StandardError => e
    Rails.logger.error("BridgeSync sync_from_bridge failed for #{self.class.name}##{id}: #{e.class} - #{e.message}")
  end

  private

  def ticket_payload
    {
      cm_support_ticket: {
        id: id,
        name: name,
        description: (description&.to_s if respond_to?(:description)),
        priority: (priority if respond_to?(:priority)),
        created_by_id: (created_by_id if respond_to?(:created_by_id)),
        created_by_name: (created_by_name if respond_to?(:created_by_name)),
        created_by_email: (created_by_email if respond_to?(:created_by_email)),
        cm_admin_version: (cm_admin_version if respond_to?(:cm_admin_version)),
        browser_name: (browser_name if respond_to?(:browser_name)),
        browser_version: (browser_version if respond_to?(:browser_version)),
        platform_ticket_id: (platform_ticket_id if respond_to?(:platform_ticket_id)),
        cm_admin_installation_id: (cm_admin_installation_id if respond_to?(:cm_admin_installation_id)),
        attachments: ticket_attachments
      },
      project_key: Rails.application.credentials.dig(:bridge, :project_key)
    }
  end

  def comment_payload
    {
      cm_comment: {
        id: id,
        cm_support_ticket_id: self.class.bridge_platform? ? commentable.platform_ticket_id : commentable_id,
        created_by_email: created_by_email,
        created_by_name: created_by_name,
        content: content&.to_s
      },
      project_key: Rails.application.credentials.dig(:bridge, :project_key)
    }
  end

  def ticket_attachments
    return [] unless respond_to?(:attachments)
    return [] unless attachments.respond_to?(:attachments)

    attachments.attachments.map do |attachment|
      base64_content = begin
        Base64.strict_encode64(attachment.blob.download)
      rescue StandardError
        nil
      end

      {
        filename: attachment.filename.to_s,
        content_type: attachment.content_type,
        byte_size: attachment.byte_size,
        content_base64: base64_content
      }
    end
  end

  def host_url
    installation = if respond_to?(:cm_admin_installation)
                     cm_admin_installation
                   elsif respond_to?(:commentable)
                     commentable&.cm_admin_installation
                   end

    if installation
      installation&.project_url.to_s
    else
      Rails.application.credentials.dig(:bridge, :host_url)
    end
  end
end
