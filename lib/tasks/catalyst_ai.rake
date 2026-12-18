namespace :catalyst do
  namespace :ai do
    desc "Delete the Catalyst AI request payloads that are already saved"
    task purge_request_payloads: :environment do
      payloads = ActiveStorage::Attachment.where(name: "request_payload",
        record_type: Catalyst::RubyLlmUsage.polymorphic_name)
      count = payloads.count
      payloads.find_each(&:purge)
      puts "Deleted #{count} request payload(s)"
    end
  end
end
