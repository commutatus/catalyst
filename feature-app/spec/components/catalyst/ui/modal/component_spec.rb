require "rails_helper"

RSpec.describe Catalyst::UI::Modal::Component do
  it "renders a labelled Bootstrap dialog with a close button" do
    render_inline(described_class.new(id: "deleteModal", title: "Delete record"))

    expect(page).to have_css("dialog.dialog#deleteModal[aria-labelledby='deleteModal-label']", visible: :all)
    expect(page).to have_css("dialog .dialog-header h5.dialog-title#deleteModal-label", text: "Delete record", visible: :all)
    expect(page).to have_css("button.btn-close[data-bs-dismiss='dialog']", visible: :all)
  end

  it "renders body and footer slots in their wrappers" do
    render_inline(described_class.new(id: "m", title: "T")) do |modal|
      modal.with_body { "Are you sure?" }
      modal.with_footer { "Footer actions" }
    end

    expect(page).to have_css(".dialog-body", text: "Are you sure?", visible: :all)
    expect(page).to have_css(".dialog-footer", text: "Footer actions", visible: :all)
  end

  it "renders plain content directly inside the dialog for self-contained forms" do
    render_inline(described_class.new(id: "m", title: "T")) { "Form markup" }

    expect(page).to have_css("dialog", text: "Form markup", visible: :all)
    expect(page).to have_no_css(".dialog-body", visible: :all)
    expect(page).to have_no_css(".dialog-footer", visible: :all)
  end

  it "omits the header and aria-labelledby when no title is given" do
    render_inline(described_class.new(id: "m")) { "Body" }

    expect(page).to have_no_css(".dialog-header", visible: :all)
    expect(page).to have_no_css("dialog[aria-labelledby]", visible: :all)
  end

  it "renders a custom header in place of the default title row" do
    render_inline(described_class.new(id: "m")) do |modal|
      modal.with_header { "<span class='custom-header'>Heads up</span>".html_safe }
    end

    expect(page).to have_css(".dialog-header .custom-header", text: "Heads up", visible: :all)
    expect(page).to have_no_css(".dialog-title", visible: :all)
  end

  it "merges extra attributes into the title element" do
    render_inline(described_class.new(id: "m", title: "T", title_attrs: {class: "fw-medium", data: {section: "x"}}))

    expect(page).to have_css("h5.dialog-title.fw-medium#m-label[data-section='x']", text: "T", visible: :all)
  end

  it "applies size, scrolling and extra attributes to the dialog" do
    render_inline(described_class.new(id: "m", title: "T", size: :lg, scrollable: true, class: "custom-dialog", data: {x: "1"}))

    expect(page).to have_css("dialog.dialog.dialog-lg.dialog-scrollable.custom-dialog[data-x='1']", visible: :all)
  end

  it "rejects unknown sizes" do
    expect { described_class.new(id: "m", title: "T", size: :huge) }.to raise_error(ArgumentError, /size must be one of/)
  end
end
