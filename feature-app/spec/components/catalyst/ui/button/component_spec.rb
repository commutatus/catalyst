require "rails_helper"

RSpec.describe Catalyst::UI::Button::Component do
  it "renders a button with the variant class and a safe default type" do
    render_inline(described_class.new(label: "Save", variant: :cta))

    expect(page).to have_css("button.btn-cta[type='button']", text: "Save")
  end

  it "renders an icon before the label" do
    render_inline(described_class.new(label: "Save", icon: "fa fa-check"))

    expect(page).to have_css("button.btn-primary i.fa.fa-check[aria-hidden='true']")
  end

  it "uses block content over the label" do
    render_inline(described_class.new(label: "Ignored")) { "From block" }

    expect(page).to have_button("From block")
  end

  it "merges extra classes and passes through other attributes" do
    render_inline(described_class.new(label: "Apply", variant: :cta, class: "ms-2", data: {behaviour: "apply"}))

    expect(page).to have_css("button.btn-cta.ms-2[data-behaviour='apply']")
  end

  it "renders a link when href is given" do
    render_inline(described_class.new(label: "Docs", variant: :secondary, href: "/docs"))

    expect(page).to have_link("Docs", href: "/docs", class: "btn-secondary")
    expect(page).to have_no_css("a[type]")
  end

  it "disables a button" do
    render_inline(described_class.new(label: "Save", disabled: true))

    expect(page).to have_button("Save", disabled: true)
  end

  it "disables a link by removing its href" do
    render_inline(described_class.new(label: "Docs", href: "/docs", disabled: true))

    expect(page).to have_css("a.disabled[aria-disabled='true'][tabindex='-1']:not([href])", text: "Docs")
  end

  it "renders the loading state with aria-busy and aria-disabled" do
    render_inline(described_class.new(label: "Save", loading: true))

    expect(page).to have_css("button[aria-busy='true'][aria-disabled='true'] .btn-spinner")
  end

  it "renders loading_text so it can swap in while busy" do
    render_inline(described_class.new(label: "Save", loading: true, loading_text: "Saving…"))

    expect(page).to have_css("button .btn-loading-label", text: "Saving…")
    expect(page).to have_css("button .btn-label", text: "Save")
  end

  it "renders the spinner markup without aria-busy when not loading" do
    render_inline(described_class.new(label: "Save"))

    expect(page).to have_css("button .btn-spinner", visible: :all)
    expect(page).to have_no_css("button[aria-busy]", visible: :all)
  end

  it "does not render spinner markup on links" do
    render_inline(described_class.new(label: "Docs", href: "/docs"))

    expect(page).to have_no_css(".btn-spinner", visible: :all)
  end

  it "omits the variant class when variant is nil" do
    render_inline(described_class.new(label: "Update", variant: nil, class: "btn-danger"))

    expect(page).to have_css("button.btn-danger", text: "Update")
    expect(page).to have_no_css("button[class*='btn-primary']")
  end

  it "rejects unknown variants" do
    expect { described_class.new(label: "Save", variant: :huge) }.to raise_error(ArgumentError, /variant must be one of/)
  end

  it "renders every variant preview" do
    render_preview(:variants)

    expect(page).to have_css("button", count: described_class::VARIANTS.size)
  end
end
