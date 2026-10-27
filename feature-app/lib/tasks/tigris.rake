namespace :tigris do
  desc "Allow browser direct uploads to the app's Tigris bucket (sets its CORS rules)"
  task configure_cors: :environment do
    service = ActiveStorage::Blob.service
    unless service.respond_to?(:client) && service.respond_to?(:bucket)
      puts "Active Storage service is #{service.class}; skipping"
      next
    end

    # Tigris matches origins exactly (no wildcard support), so whitelist the
    # app's own review domains: the custom domain and the Fly default.
    origins = []
    origins << "https://#{ENV["APP_HOST"]}" if ENV["APP_HOST"].present?
    origins << "https://#{ENV["FLY_APP_NAME"]}.fly.dev" if ENV["FLY_APP_NAME"].present?
    if origins.empty?
      puts "No review domains in APP_HOST/FLY_APP_NAME; skipping"
      next
    end

    # S3Service#client is an Aws::S3::Resource; the low-level client is one level down.
    service.client.client.put_bucket_cors(
      bucket: service.bucket.name,
      cors_configuration: {
        cors_rules: [
          {
            allowed_origins: origins,
            allowed_methods: %w[GET HEAD PUT POST],
            allowed_headers: ["*"],
            expose_headers: %w[ETag],
            max_age_seconds: 3600
          }
        ]
      }
    )
    puts "Set CORS rules on Tigris bucket #{service.bucket.name} for #{origins.join(", ")}"
  end
end
