require "rails_helper"

RSpec.describe "DemoForm bulk media upload", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: "Gallery Form", age: 25, user:) }
  let(:media_file) { Rails.root.join("spec/support/fixtures/Image1.jpg") }

  before { login_as(user) }

  it "uploads media files through the row action modal" do
    open_bulk_upload_modal

    attach_file "demo_form_attachments", media_file, make_visible: true

    eventually do
      expect(page).to have_css("dialog input[type='hidden'][name='demo_form[attachments][]']", visible: :all, wait: 0)
    end
    expect(page).to have_css("[data-section='destroy-attachment'] .ct-upload-file-info")

    click_button "Upload Media"

    sub_form = nil
    eventually do
      sub_form = demo_form.sub_forms.reload.first
      expect(sub_form).not_to be_nil
    end

    expect(sub_form.name).to eq("Image1.jpg")
    expect(sub_form.attachment).to be_attached
  end

  it "disables the modal submit button while files are uploading" do
    throttle_uploads
    open_bulk_upload_modal

    attach_file "demo_form_attachments", media_file, make_visible: true

    expect(page).to have_css("dialog form[data-uploading='true']")
    expect(page).to have_css("dialog .dialog-footer [data-behaviour='custom_form_submit'][disabled]")

    restore_network

    eventually do
      expect(page).to have_css("dialog input[type='hidden'][name='demo_form[attachments][]']", visible: :all, wait: 0)
    end
    expect(page).to have_css("dialog form[data-uploading='false']")
    expect(page).to have_no_css("dialog .dialog-footer [data-behaviour='custom_form_submit'][disabled]")
  ensure
    restore_network
  end

  it "aborts in-flight uploads when the modal is closed" do
    throttle_uploads
    open_bulk_upload_modal

    attach_file "demo_form_attachments", media_file, make_visible: true
    expect(page).to have_css("dialog form[data-uploading='true']")

    find("dialog .btn-close").click
    expect(page).to have_no_selector("dialog[open]")

    eventually do
      expect(page).to have_css("dialog form[data-uploading='false']", visible: :all, wait: 0)
    end
    expect(page).to have_no_css("dialog input[type='hidden'][name='demo_form[attachments][]']", visible: :all)
    eventually do
      expect(page.evaluate_script(<<~JS)).to be(true)
        Array.from(document.querySelectorAll("dialog [data-section='destroy-attachment']"))
          .every((wrapper) => wrapper._upload?.uploader?.aborted === true)
      JS
    end
  ensure
    restore_network
  end

  it "asks for confirmation before leaving the page during an upload" do
    throttle_uploads
    visit "/cm_admin/demo_forms/new"
    fill_progressive_step0_required
    navigate_to_progressive_field("documents")

    attach_file "demo_form_documents", media_file, make_visible: true
    expect(page).to have_css("form[data-uploading='true']")

    dismiss_confirm { find(".ct-sidebar__logo-header a").click }
    expect(page).to have_current_path("/cm_admin/demo_forms/new")
    expect(page).to have_css("form[data-uploading='true']")

    accept_confirm { find(".ct-sidebar__logo-header a").click }
    eventually { expect(page.current_path).not_to eq("/cm_admin/demo_forms/new") }
  ensure
    restore_network
  end

  describe "grid nested form upload cards" do
    it "shows the file name and remove control for a non-image file" do
      sub_form = FactoryBot.create(:sub_form, demo_form:, name: "Contract")
      sub_form.attachment.attach(
        io: File.open(Rails.root.join("spec/support/fixtures/sample.pdf")),
        filename: "quarterly-report-2026-final.pdf",
        content_type: "application/pdf"
      )

      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"
      navigate_to_progressive_step(8)

      card = find(".grid-table .nested-fields")
      expect(card).to have_css("[data-section='destroy-attachment'] .btn-link", text: "quarterl...nal.pdf")
      expect(card).to have_css("[data-section='destroy-attachment'] .ct-upload-file-info")
      expect(card).to have_css("[data-section='destroy-attachment'] .btn-ghost")
      expect(card).to have_css("img[src*='preview_unavailable']")
    end
  end

  private

  def open_bulk_upload_modal
    visit "/cm_admin/demo_forms"

    row = all("tbody tr").find { |table_row| table_row.text.include?("Gallery Form") }
    row.hover
    row.find(".btn-ghost[data-bs-toggle='menu']").click
    find(".popup-option", text: "Bulk Upload Media").click
    expect(page).to have_selector("dialog[open]", wait: 5)
  end

  # Throttles upload throughput so direct uploads stay in flight long enough
  # to observe the in-progress UI state.
  def throttle_uploads(bytes_per_second = 20_000)
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.emulateNetworkConditions",
      offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: bytes_per_second)
  end

  def restore_network
    page.driver.browser.execute_cdp("Network.emulateNetworkConditions",
      offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1)
  end
end
