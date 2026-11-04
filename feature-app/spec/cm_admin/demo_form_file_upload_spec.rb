require "rails_helper"

# Covers the direct-upload progress-bar behavior added to the file upload
# fields: submit-button disabling (form pages and modal footers), deferred
# submits, page-leave warnings, file-type preview icons and the server-side
# signed_id/UploadedFile param helpers.
RSpec.describe "DemoForm file uploads", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  let(:fixtures) { Rails.root.join("spec/support/fixtures") }
  let(:submit_button) { "[data-behaviour='form_submit']" }

  # Wraps DirectFileUploader#upload so its promise resolves `ms` after the real
  # upload finishes — keeps the "uploading" window open long enough to assert.
  def stall_direct_uploads(ms)
    page.evaluate_async_script(<<~JS, ms)
      const delay = arguments[0];
      const done = arguments[arguments.length - 1];
      import("cm_admin/utils/direct_file_uploader").then((mod) => {
        const proto = mod.DirectFileUploader.prototype;
        if (!proto.__cmStalled) {
          const orig = proto.upload;
          proto.upload = function () {
            const result = orig.call(this);
            return new Promise((resolve, reject) => {
              setTimeout(() => result.then(resolve, reject), delay);
            });
          };
          proto.__cmStalled = true;
        }
        done(true);
      });
    JS
  end

  def track_pending_upload(selector)
    page.evaluate_async_script(<<~JS, selector)
      const formSelector = arguments[0];
      const done = arguments[arguments.length - 1];
      import("cm_admin/utils/upload_form_state").then((m) => {
        const form = document.querySelector(formSelector);
        window.__uploadDone = m.trackPendingUpload(form);
        done(m.hasPendingUploads(form));
      });
    JS
  end

  describe "submit button state during direct upload" do
    it "disables the submit button with the upload tooltip while a file uploads" do
      visit "/cm_admin/demo_forms/new"
      stall_direct_uploads(1500)

      attach_file "demo_form_documents", fixtures.join("sample.pdf"), make_visible: true

      expect(page).to have_css("form[data-uploading='true']")
      expect(page).to have_css("#{submit_button}[disabled]")
      # Bootstrap-standard disabled state: the primary background stays filled
      # rather than falling back to the transparent .btn defaults.
      bg = page.evaluate_script(
        "getComputedStyle(document.querySelector(\"#{submit_button}\")).backgroundColor"
      )
      expect(bg).not_to eq("rgba(0, 0, 0, 0)")

      has_tooltip = page.evaluate_script(
        "window.bootstrap.Tooltip.getInstance(" \
        "document.querySelector('.form-submit-button-container .btn-group')) !== null"
      )
      expect(has_tooltip).to be(true)
    end

    it "re-enables the submit button once the upload settles" do
      visit "/cm_admin/demo_forms/new"
      stall_direct_uploads(500)

      attach_file "demo_form_documents", fixtures.join("sample.pdf"), make_visible: true

      expect(page).to have_css("#{submit_button}[disabled]")
      expect(page).to have_no_css("#{submit_button}[disabled]")
      expect(page).to have_css("form[data-uploading='false']")
      expect(page).to have_css(".cm-upload-progress.complete", text: "Complete")
    end

    it "defers a submit triggered while uploads are pending and submits after they settle" do
      visit "/cm_admin/demo_forms/new"

      fill_in "demo_form_name", with: "Deferred Submit Form"
      fill_in "demo_form_age", with: 42
      choose user.full_name, allow_label_click: true

      stall_direct_uploads(800)
      attach_file "demo_form_documents", fixtures.join("sample.pdf"), make_visible: true
      expect(page).to have_css("form[data-uploading='true']")

      # A native submit during the pending window must be held, not dropped.
      page.execute_script("document.querySelector('#new_demo_form').requestSubmit()")
      expect(page).to have_css("form[data-waiting-submit='true']")

      expect(page).to have_current_path(%r{/cm_admin/demo_forms/\d+}, wait: 15)
      expect(page).to have_css(".toast", text: "Demo Form was created.")
      expect(DemoForm.find_by(name: "Deferred Submit Form").documents).to be_attached
    end
  end

  describe "modal submit button during direct upload" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Modal Upload Form", age: 30,
        currency_id: FactoryBot.create(:constant, :currency, name: "USD").id,
        user_id: user.id)
    end

    def open_upload_modal
      visit "/cm_admin/demo_forms"
      form_row = all("tbody tr").find { |row| row.text.include?("Modal Upload Form") }
      form_row.hover
      form_row.find(".btn-ghost.dropdown-toggle").click
      find(".popup-option", text: "Upload Documents").click
      expect(page).to have_css(".modal", text: "Upload Documents")
    end

    it "disables the modal footer submit button while a file uploads" do
      open_upload_modal
      stall_direct_uploads(1500)

      within(".modal") do
        attach_file "demo_form_documents", fixtures.join("sample.pdf"), make_visible: true
      end

      expect(page).to have_css(".modal [data-controller~='custom-form-submit'][disabled]")

      has_tooltip = page.evaluate_script(
        "window.bootstrap.Tooltip.getInstance(" \
        "document.querySelector('.modal.show .modal-footer')) !== null"
      )
      expect(has_tooltip).to be(true)
    end

    it "re-enables the modal submit button and attaches the file on submit" do
      open_upload_modal
      stall_direct_uploads(500)

      within(".modal") do
        attach_file "demo_form_documents", fixtures.join("sample.pdf"), make_visible: true
      end

      expect(page).to have_no_css(".modal [data-controller~='custom-form-submit'][disabled]")

      click_button "Upload"
      expect(page).to have_no_css(".modal.show", wait: 10)
      expect(form.reload.documents).to be_attached
    end
  end

  describe "leaving the page during upload" do
    it "warns on beforeunload and turbo:before-visit while uploads are pending" do
      visit "/cm_admin/demo_forms/new"

      expect(track_pending_upload("#new_demo_form")).to be(true)

      unload_blocked = page.evaluate_script(<<~JS)
        (() => {
          const event = new Event("beforeunload", { cancelable: true });
          window.dispatchEvent(event);
          return event.defaultPrevented;
        })()
      JS
      expect(unload_blocked).to be(true)

      visit_blocked = page.evaluate_script(<<~JS)
        (() => {
          window.confirm = () => false;
          const event = new Event("turbo:before-visit", { bubbles: true, cancelable: true });
          document.dispatchEvent(event);
          return event.defaultPrevented;
        })()
      JS
      expect(visit_blocked).to be(true)
    end

    it "does not warn once pending uploads settle" do
      visit "/cm_admin/demo_forms/new"

      expect(track_pending_upload("#new_demo_form")).to be(true)
      page.execute_script("window.__uploadDone()")

      unload_blocked = page.evaluate_script(<<~JS)
        (() => {
          const event = new Event("beforeunload", { cancelable: true });
          window.dispatchEvent(event);
          return event.defaultPrevented;
        })()
      JS
      expect(unload_blocked).to be(false)

      visit_blocked = page.evaluate_script(<<~JS)
        (() => {
          window.confirm = () => false;
          const event = new Event("turbo:before-visit", { bubbles: true, cancelable: true });
          document.dispatchEvent(event);
          return event.defaultPrevented;
        })()
      JS
      expect(visit_blocked).to be(false)
    end
  end

  describe "file preview rows" do
    it "renders pdf and video files as file-type icons on a single row" do
      visit "/cm_admin/demo_forms/new"

      attach_file "demo_form_documents", [
        fixtures.join("sample.pdf"),
        fixtures.join("sample.mp4")
      ], make_visible: true

      expect(page).to have_css(".cm-upload-file-icon.fa-file-pdf")
      expect(page).to have_css(".cm-upload-file-icon.fa-file-video")

      # Card-layout regression: icon, file info and remove button share one
      # line instead of the remove button wrapping onto its own centered row.
      aligned = page.evaluate_script(<<~JS)
        [...document.querySelectorAll("[data-section='destroy-attachment']")].every((row) => {
          const icon = row.querySelector(".cm-upload-file-icon, img");
          const remove = row.querySelector(".btn-ghost");
          if (!icon || !remove) return true;
          const a = icon.getBoundingClientRect();
          const b = remove.getBoundingClientRect();
          return a.top < b.bottom && b.top < a.bottom;
        });
      JS
      expect(aligned).to be(true)
    end
  end
end

RSpec.describe "CmAdmin::Utils file param helpers" do
  let(:blob) do
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("contents"), filename: "report.pdf", content_type: "application/pdf"
    )
  end

  describe ".uploaded_file_name" do
    it "resolves an Active Storage signed id to the blob filename" do
      expect(CmAdmin::Utils.uploaded_file_name(blob.signed_id)).to eq("report.pdf")
    end

    it "returns original_filename for uploaded file objects" do
      file = Struct.new(:original_filename).new("plain.txt")
      expect(CmAdmin::Utils.uploaded_file_name(file)).to eq("plain.txt")
    end

    it "returns the raw value for strings that are not signed ids" do
      expect(CmAdmin::Utils.uploaded_file_name("bogus")).to eq("bogus")
    end
  end

  describe ".uploaded_file_blob" do
    it "resolves a signed id to its blob" do
      expect(CmAdmin::Utils.uploaded_file_blob(blob.signed_id)).to eq(blob)
    end

    it "returns nil for uploaded file objects and invalid strings" do
      file = Struct.new(:original_filename).new("plain.txt")
      expect(CmAdmin::Utils.uploaded_file_blob(file)).to be_nil
      expect(CmAdmin::Utils.uploaded_file_blob("bogus")).to be_nil
    end
  end
end
