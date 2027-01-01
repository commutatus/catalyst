require "rails_helper"

RSpec.describe "Catalyst placeholder images" do
  let(:display_view) { ActionView::Base.empty.extend(Catalyst::ViewHelpers::FieldDisplayHelper) }
  let(:form_view) { ActionView::Base.empty.extend(Catalyst::ViewHelpers::FormFieldHelper) }

  describe "placeholder image constants" do
    it "points at the packaged SVG assets" do
      expect(Catalyst::FILE_NOT_AVAILABLE_IMAGE_PATH).to eq("image_not_available.svg")
      expect(Catalyst::PREVIEW_NOT_AVAILABLE_IMAGE_PATH).to eq("preview_unavailable.svg")
    end

    it "ships the referenced assets in the engine" do
      images_dir = Catalyst::Engine.root.join("app/assets/images")
      expect(images_dir.join("image_not_available.svg")).to exist
      expect(images_dir.join("preview_unavailable.svg")).to exist
    end
  end

  describe "Catalyst::ViewHelpers::FieldDisplayHelper" do
    let(:field) { double(field_name: "avatar", field_type: :image, height: 50, width: 50) }

    it "renders the packaged placeholder when an image field has no attachment" do
      ar_object = double(avatar: double(attached?: false))

      html = display_view.show_field_value(ar_object, field)

      expect(html).to include(display_view.image_path(Catalyst::FILE_NOT_AVAILABLE_IMAGE_PATH))
      expect(html).to include("ct-file-placeholder")
      expect(html).not_to include("s3.ap-south-1.amazonaws.com")
    end

    it "renders the packaged placeholder for non-image attachments" do
      attachment = double(content_type: "application/pdf", url: "/files/report.pdf")

      html = display_view.send(:attachment_with_preview, attachment, field)

      expect(html).to include(display_view.image_path(Catalyst::FILE_NOT_AVAILABLE_IMAGE_PATH))
      expect(html).to include("ct-file-placeholder")
      expect(html).not_to include("s3.ap-south-1.amazonaws.com")
    end
  end

  describe "Catalyst::ViewHelpers::FormFieldHelper#attachment_with_icon" do
    it "renders the preview-unavailable placeholder for non-image attachments" do
      ct_field = double(image_preview: false, input_type: :multi_file_upload)
      attachment = double(
        id: 1,
        url: "/files/report.pdf",
        filename: "report.pdf",
        content_type: "application/pdf"
      )

      html = form_view.attachment_with_icon(ct_field, attachment, attachment_name: "files")

      expect(html).to include(form_view.image_path(Catalyst::PREVIEW_NOT_AVAILABLE_IMAGE_PATH))
      expect(html).not_to include("preview_unavailable.png")
    end
  end

  describe "code references" do
    it "has no references to the old placeholder image URLs" do
      engine_root = Catalyst::Engine.root
      offenders = Dir[engine_root.join("{app,lib}/**/*.{rb,slim,js}")]
        .select { |path| File.read(path).match?(%r{s3\.ap-south-1\.amazonaws\.com/gem_static_assets|hawaiilife\.com|preview_unavailable\.png|image_not_available\.png}) }

      expect(offenders).to be_empty
    end
  end
end
