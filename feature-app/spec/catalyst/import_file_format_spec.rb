require "rails_helper"

RSpec.describe "Import file format validation", type: :request do
  before { catalyst_sign_in }

  it "renders the import input with CSV and XLSX accept formats" do
    get "/catalyst/ct_roles/import"

    expect(response).to have_http_status(:ok)
    input = Nokogiri::HTML5(response.body).at_css("input[type='file'][data-single-file-upload-target='input']")
    expect(input["accept"]).to eq(".csv,.xlsx")
    expect(response.body).to include("Save the file as a CSV or XLSX")
  end
end

RSpec.describe "Import file format validation in the browser", type: :system do
  include Warden::Test::Helpers

  let!(:admin_user) { FactoryBot.create(:admin_user) }

  before { login_as(admin_user) }

  it "rejects invalid files selected by browsing or dropped onto the field" do
    visit "/catalyst/ct_roles/import"
    expect(page).to have_css("input[type='file'][accept='.csv,.xlsx']", visible: :all)

    page.execute_script(<<~JS)
      window.capturedToasts = [];
      window.toastMessage = (message, type) => window.capturedToasts.push({ message, type });
    JS

    attach_file "ct_file_import[import_file]", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

    expect(alert_messages.last).to include("Unsupported file format(s): sample.pdf")
    expect(alert_messages.last).to include(".csv, .xlsx")
    expect(toast_messages.last["type"]).to eq("error")
    expect(file_input_value).to eq("")
    expect(page).to have_no_css("[data-section='destroy-attachment']")

    page.execute_script(<<~JS)
      const input = document.querySelector(
        "input[type='file'][data-single-file-upload-target='input']",
      );
      const dataTransfer = new DataTransfer();
      dataTransfer.items.add(new File(["bad"], "bad.txt", { type: "text/plain" }));
      const dropTarget = input.closest("[data-controller~='single-file-upload']");
      dropTarget.dispatchEvent(
        new DragEvent("drop", {
          bubbles: true,
          cancelable: true,
          dataTransfer,
        }),
      );
    JS

    expect(alert_messages.last).to include("Unsupported file format(s): bad.txt")
    expect(file_input_value).to eq("")
    expect(page).to have_no_css("[data-section='destroy-attachment']")

    attach_file "ct_file_import[import_file]", Rails.root.join("spec/support/fixtures/import.csv"), make_visible: true

    expect(alert_messages.length).to eq(2)
    expect(page).to have_css("[data-section='destroy-attachment']")
  end

  def toast_messages
    page.evaluate_script("window.capturedToasts || []")
  end

  def alert_messages
    toast_messages.map { |toast| toast["message"] }
  end

  def file_input_value
    page.evaluate_script(
      "document.querySelector(\"input[type='file'][data-single-file-upload-target='input']\")?.value"
    )
  end
end
