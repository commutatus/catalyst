require "rails_helper"
require "active_storage/service/s3_service"

RSpec.describe Catalyst::ContentSecurityPolicy do
  subject(:directives) { described_class.build.directives }

  describe ".build" do
    it "allows Google Tag Manager only when it is on" do
      expect(directives["script-src"].join).not_to include("googletagmanager.com")

      allow(Catalyst.config).to receive(:gtm_enabled?).and_return(true)
      expect(described_class.build.directives["script-src"]).to include("https://www.googletagmanager.com")
    end

    it "adds the host app's sources to the defaults" do
      allow(Catalyst.config).to receive(:content_security_policy_sources)
        .and_return({:img_src => ["https://images.example.com"], "worker_src" => :blob, :report_uri => "/csp-reports"})

      expect(directives["img-src"]).to include("'self'", "https://images.example.com")
      expect(directives["worker-src"]).to eq(["blob:"])
      expect(directives["report-uri"]).to eq(["/csp-reports"])
    end

    it "allows the asset host" do
      allow(Rails.application.config).to receive(:asset_host).and_return("assets.example.com")

      expect(directives.values_at("script-src", "style-src", "font-src", "img-src")).to all(include("https://assets.example.com"))
    end

    it "allows the logo's host and the storage host" do
      allow(described_class).to receive(:storage_origin).and_return("https://bucket.example.com")
      allow(Rails.configuration.x.project_settings).to receive(:logo_url).and_return("https://logos.example.com/logo.png")

      expect(directives["img-src"]).to include("https://logos.example.com", "https://bucket.example.com")
      expect(directives["connect-src"]).to include("https://bucket.example.com")
      expect(directives["media-src"]).to include("https://bucket.example.com")
    end
  end

  describe ".storage_origin" do
    it "is nil when the app serves the files" do
      expect(described_class.storage_origin).to be_nil
    end

    it "is the bucket's origin for S3" do
      service = ActiveStorage::Service::S3Service.new(
        bucket: "uploads", region: "eu-west-1", access_key_id: "id", secret_access_key: "secret"
      )
      allow(ActiveStorage::Blob).to receive(:service).and_return(service)

      expect(described_class.storage_origin).to eq("https://uploads.s3.eu-west-1.amazonaws.com")
    end

    it "is nil when the service can't give a URL" do
      allow(ActiveStorage::Blob).to receive(:service).and_return(Object.new)

      expect(described_class.storage_origin).to be_nil
    end
  end

  describe ".origin" do
    it "keeps only the scheme, host and custom port" do
      expect(described_class.origin("https://cdn.example.com/logo.png?x=1")).to eq("https://cdn.example.com")
      expect(described_class.origin("http://localhost:9000/bucket")).to eq("http://localhost:9000")
      expect(described_class.origin("//cdn.example.com/logo.png")).to eq("https://cdn.example.com")
    end

    it "is nil for paths and invalid URLs" do
      expect([nil, "", "/assets/logo.png", "https://bad host/"].map { |url| described_class.origin(url) }).to all(be_nil)
    end
  end
end
