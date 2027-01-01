require "rails_helper"

RSpec.describe "Rich text video player on show page", type: :system do
  include Warden::Test::Helpers

  around do |example|
    previewers = ActiveStorage.previewers
    ActiveStorage.previewers = []
    example.run
  ensure
    ActiveStorage.previewers = previewers
  end

  let!(:admin_user) { FactoryBot.create(:admin_user) }
  let(:video_blob) do
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("video"), filename: "demo-clip.mp4",
      content_type: "video/mp4", identify: false)
  end
  let(:pdf_blob) do
    ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("spec/support/fixtures/sample.pdf")), filename: "report.pdf",
      content_type: "application/pdf", identify: false)
  end
  let!(:demo_form) do
    FactoryBot.create(:demo_form).tap do |record|
      attachments = [video_blob, pdf_blob].map { |blob| ActionText::Attachment.from_attachable(blob).to_html }
      record.update!(content: "<p>Walkthrough</p>#{attachments.join}")
    end
  end

  before do
    login_as(admin_user)
    visit "/catalyst/demo_forms/#{demo_form.id}"
  end

  it "plays the video inline with speed controls and a download link" do
    within(".ct-video-player") do
      expect(page).to have_css("video[controls]")
      expect(page).to have_css("label.ct-video-player-speed", text: "Speed")
      expect(page).to have_css(".combobox-toggle[data-video-player-target='speed']", text: "1x")
      %w[0.5x 1x 1.25x 1.5x 2x].each do |rate|
        expect(page).to have_css(".menu-item", text: rate, visible: :all)
      end
      expect(page).to have_css("a.ct-video-player-download[title*='demo-clip.mp4']", text: "Download")

      select_combobox_option "1.5x", "[data-video-player-target='speed']"
    end

    expect(page.evaluate_script("document.querySelector('.ct-video-player video').playbackRate")).to eq(1.5)
  end

  it "keeps non-video attachments unchanged" do
    expect(page).to have_css(".ct-video-player", count: 1)
    expect(page).to have_css("action-text-attachment[content-type='application/pdf'] .attachment__name", text: "report.pdf")
  end
end
