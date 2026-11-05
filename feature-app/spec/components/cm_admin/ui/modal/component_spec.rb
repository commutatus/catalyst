require "rails_helper"

RSpec.describe CmAdmin::UI::Modal::Component do
  it "renders a labelled Bootstrap modal with a close button" do
    render_inline(described_class.new(id: "deleteModal", title: "Delete record"))

    expect(page).to have_css(".modal.fade#deleteModal[tabindex='-1'][aria-labelledby='deleteModal-label']")
    expect(page).to have_css(".modal-dialog .modal-content .modal-header h5#deleteModal-label", text: "Delete record")
    expect(page).to have_css("button.btn-close[data-bs-dismiss='modal']")
  end

  it "renders body and footer slots in their wrappers" do
    render_inline(described_class.new(id: "m", title: "T")) do |modal|
      modal.with_body { "Are you sure?" }
      modal.with_footer { "Footer actions" }
    end

    expect(page).to have_css(".modal-body", text: "Are you sure?")
    expect(page).to have_css(".modal-footer", text: "Footer actions")
  end

  it "renders plain content directly inside the modal content for self-contained forms" do
    render_inline(described_class.new(id: "m", title: "T")) { "Form markup" }

    expect(page).to have_css(".modal-content", text: "Form markup")
    expect(page).to have_no_css(".modal-body")
    expect(page).to have_no_css(".modal-footer")
  end

  it "applies size, scrolling and dialog attributes" do
    render_inline(described_class.new(id: "m", title: "T", size: :lg, scrollable: true,
      dialog_attrs: {"class" => "custom-dialog", "data-x" => "1"}))

    expect(page).to have_css(".modal-dialog.modal-lg.modal-dialog-scrollable.custom-dialog[data-x='1']")
  end

  it "rejects unknown sizes" do
    expect { described_class.new(id: "m", title: "T", size: :huge) }.to raise_error(ArgumentError, /size must be one of/)
  end
end
