require "rails_helper"

RSpec.describe CmAdmin::UI::VideoPlayer::Component do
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

    expect(page).to have_select("Speed", options: %w[0.5x 1x 1.25x 1.5x 2x], selected: "1x")
    expect(page).to have_css("[data-controller='video-player'] select[data-video-player-target='speed']")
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
