require "rails_helper"

RSpec.describe Catalyst::UI::Toast::Component do
  it "renders a Bootstrap toast coloured by its theme" do
    render_inline(described_class.new(message: "Saved", type: :success))

    expect(page).to have_css(".toast-container.ct-toast-container .toast.theme-success[data-behaviour='toast'][data-controller='toast']")
    expect(page).to have_no_css(".toast i")
    expect(page).to have_css(".toast .toast-body", text: "Saved")
    expect(page).to have_css(".toast button.btn-close[data-bs-dismiss='toast']")
  end

  it "maps Rails flash keys to themes" do
    {notice: "info", success: "success", alert: "danger", error: "danger"}.each do |flash_key, theme|
      render_inline(described_class.new(message: "Hi", type: flash_key.to_s))

      expect(page).to have_css(".toast.theme-#{theme}")
    end
  end

  it "announces errors assertively and other toasts politely" do
    render_inline(described_class.new(message: "Failed", type: :danger))
    expect(page).to have_css(".toast[role='alert'][aria-live='assertive']")

    render_inline(described_class.new(message: "Done", type: :success))
    expect(page).to have_css(".toast[role='status'][aria-live='polite']")
  end

  it "renders the message as HTML, as flash messages may hold links" do
    render_inline(described_class.new(message: "Created. <a class='toast-link' href='/x'>View now.</a>", type: :success))

    expect(page).to have_link("View now.", href: "/x", class: "toast-link")
  end

  it "shows an icon when given one" do
    render_inline(described_class.new(message: "Done", type: :success, icon: "fa fa-circle-check"))

    expect(page).to have_css(".toast-body i.fa-circle-check[aria-hidden='true'] + div", text: "Done")
  end

  it "keeps the toast on screen when autohide is off" do
    render_inline(described_class.new(message: "Pinned", autohide: false))
    expect(page).to have_css(".toast[data-bs-autohide='false']")

    render_inline(described_class.new(message: "Hides"))
    expect(page).to have_no_css(".toast[data-bs-autohide]")
  end

  it "renders each preview" do
    %i[success danger warning info with_icon with_link].each do |preview|
      render_preview(preview)

      expect(page).to have_css(".toast")
    end
  end

  it "finds the theme for a type or flash key" do
    expect(described_class.theme_for("alert")).to eq(:danger)
    expect(described_class.theme_for(:warning)).to eq(:warning)
    expect(described_class.theme_for("custom")).to be_nil
    expect(described_class.theme_for(nil)).to be_nil
  end

  it "rejects unknown types" do
    expect { described_class.new(message: "X", type: :purple) }.to raise_error(ArgumentError, /type must be one of/)
  end
end
