require "rails_helper"

RSpec.describe Catalyst::ApplicationHelper, type: :helper do
  let(:video_blob) do
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("video"), filename: "demo-clip.mp4",
      content_type: "video/mp4", identify: false)
  end
  let(:pdf_blob) do
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("pdf"), filename: "report.pdf",
      content_type: "application/pdf", identify: false)
  end
  let(:demo_form) { FactoryBot.create(:demo_form) }

  before do
    ActiveStorage::Current.url_options = {host: "http://example.com"}
    demo_form.update!(content: "<p>Notes</p>#{attachment_html(video_blob)}#{attachment_html(pdf_blob)}")
  end

  def attachment_html(blob)
    ActionText::Attachment.from_attachable(blob).to_html
  end

  def parse(html)
    Nokogiri::HTML.fragment(html.to_s)
  end

  def attachment_html_with_caption(blob, caption)
    parse(attachment_html(blob)).tap do |fragment|
      fragment.at_css("action-text-attachment")["caption"] = caption
    end.to_html
  end

  shared_examples "rich text with markup in attachment captions" do
    let(:caption) { '><figcaption></figcaption><img class="from-caption" src="x"><img class="from-caption" src="y">' }

    # The default since Rails 7.1; feature-app still loads older defaults.
    around do |example|
      original = ActionText::ContentHelper.sanitizer
      ActionText::ContentHelper.sanitizer = Rails::HTML5::SafeListSanitizer.new
      example.run
    ensure
      ActionText::ContentHelper.sanitizer = original
    end

    before do
      demo_form.update!(content: attachment_html_with_caption(video_blob, caption) + attachment_html_with_caption(pdf_blob, caption))
    end

    it "keeps the caption as text" do
      expect(rendered.css(".from-caption")).to be_empty
      expect(rendered.css("action-text-attachment").pluck("caption")).to eq([caption, caption])
    end
  end

  shared_examples "a rich text video player" do
    it "renders the video inline with playback speed options and a download link" do
      player = rendered.at_css(".ct-video-player[data-controller='video-player']")

      expect(player).to be_present
      expect(player.at_css("video[controls]")["src"]).to match(%r{\A/rails/active_storage/blobs/.+/demo-clip\.mp4\?disposition=inline\z})
      expect(player.css(".menu > .menu-item").map(&:text)).to eq(%w[0.5x 1x 1.25x 1.5x 2x])
      expect(player.at_css(".menu-item.selected").text).to eq("1x")

      download = player.at_css("a.attachment__download")
      expect(download["href"]).to match(%r{/rails/active_storage/disk/.+/demo-clip\.mp4\z})
      expect(download["title"]).to include("demo-clip.mp4")
    end

    it "does not render the raw filename and size caption for the video" do
      video_attachment = rendered.at_css("action-text-attachment[content-type='video/mp4']")

      expect(video_attachment.at_css("figcaption")).to be_nil
    end
  end

  describe "#comment_content_with_downloads" do
    subject(:rendered) { parse(helper.comment_content_with_downloads(demo_form.content)) }

    it_behaves_like "a rich text video player"
    it_behaves_like "rich text with markup in attachment captions"

    it "keeps the download caption for non-video attachments" do
      pdf_attachment = rendered.at_css("action-text-attachment[content-type='application/pdf']")

      expect(pdf_attachment.at_css(".ct-video-player")).to be_nil
      expect(pdf_attachment.at_css("a.attachment__name").text).to eq("report.pdf")
      expect(pdf_attachment.at_css("a.attachment__download")["href"]).to match(%r{/rails/active_storage/disk/.+/report\.pdf\z})
    end
  end

  describe "#rich_text_content_with_video_player" do
    subject(:rendered) { parse(helper.rich_text_content_with_video_player(demo_form.content)) }

    it_behaves_like "a rich text video player"
    it_behaves_like "rich text with markup in attachment captions"

    it "leaves non-video attachments unchanged" do
      original = parse(demo_form.content.to_s).at_css("action-text-attachment[content-type='application/pdf']")
      pdf_attachment = rendered.at_css("action-text-attachment[content-type='application/pdf']")

      expect(pdf_attachment.to_html).to eq(original.to_html)
    end

    it "returns blank content as is" do
      expect(helper.rich_text_content_with_video_player(nil)).to be_nil
    end
  end

  describe "#email_safe_html" do
    subject(:rendered) { parse(helper.email_safe_html(demo_form.content)) }

    it_behaves_like "rich text with markup in attachment captions"

    it "limits images to the width of the email and keeps their own styles" do
      demo_form.update!(content: '<img src="a.png"><img src="b.png" style="width: 50px;">')

      expect(rendered.css("img").pluck("style")).to match([
        "max-width:100%;height:auto;display:block;",
        a_string_matching(/\Amax-width:100%;height:auto;display:block;\s*width:\s*50px;?\z/)
      ])
    end
  end
end
