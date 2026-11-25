require "rails_helper"

RSpec.describe Catalyst::UI::VideoPlayer::Component do
  let(:blob) do
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("video"), filename: "demo-clip.mp4",
      content_type: "video/mp4", identify: false)
  end

  before { ActiveStorage::Current.url_options = {host: "http://example.com"} }

  it "renders an inline video with native controls" do
    render_inline(described_class.new(blob:))

    video = page.find("video.cm-video-player-media[controls][playsinline]")
    expect(video[:src]).to match(%r{\A/rails/active_storage/blobs/.+/demo-clip\.mp4\?disposition=inline\z})
    expect(video[:controlslist]).to eq("noplaybackrate")
  end

  it "offers the playback speeds with 1x selected" do
    render_inline(described_class.new(blob:))

    toggle = page.find(".combobox-toggle[data-video-player-target='speed']")
    expect(toggle[:value]).to eq("1")
    expect(toggle.text).to include("1x")
    expect(page).to have_css(".menu-item[data-bs-value='0.5']", text: "0.5x")
    expect(page).to have_css(".menu-item[data-bs-value='1.25']", text: "1.25x")
    expect(page).to have_css(".menu-item[data-bs-value='1.5']", text: "1.5x")
    expect(page).to have_css(".menu-item[data-bs-value='2']", text: "2x")
  end

  it "links to the blob download with the filename and size in the tooltip" do
    render_inline(described_class.new(blob:))

    download = page.find("a.attachment__download.cm-video-player-download", text: "Download")
    expect(download[:href]).to match(%r{/rails/active_storage/disk/.+/demo-clip\.mp4\z})
    expect(download[:title]).to eq("Download demo-clip.mp4 (5 Bytes)")
  end

  it "renders the playground preview" do
    render_preview(:playground)

    expect(page).to have_css(".cm-video-player video[controls]")
  end
end
