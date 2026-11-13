require "rails_helper"

RSpec.describe CmAdmin::UI::Toast::Component do
  it "renders the title, body and icon in a toast of the given type" do
    render_inline(described_class.new(title: "Export ready", body: "42 rows", type: :success))

    expect(page).to have_css(".toast.cm-notification--success[role='status'] .cm-notification__icon i.fa-circle-check")
    expect(page).to have_css(".cm-notification__title", text: "Export ready")
    expect(page).to have_css(".cm-notification__body", text: "42 rows")
    expect(page).to have_css(".toast button.cm-notification__close[data-bs-dismiss='toast'][aria-label='Close']")
  end

  it "announces danger toasts assertively" do
    render_inline(described_class.new(title: "Import failed", type: :danger))

    expect(page).to have_css(".toast.cm-notification--danger[role='alert'][aria-live='assertive']")
  end

  it "escapes HTML in the title and body" do
    render_inline(described_class.new(title: "<em>Hi</em>", body: "<script>alert(1)</script>"))

    expect(page).to have_no_css(".toast em")
    expect(page).to have_no_css(".toast script", visible: :all)
    expect(page).to have_css(".cm-notification__title", text: "<em>Hi</em>")
  end

  it "renders a link only when one is given" do
    render_inline(described_class.new(title: "Export ready", link: "/cm_admin/ct_file_exports/1", link_text: "View export"))
    expect(page).to have_link("View export", href: "/cm_admin/ct_file_exports/1", class: "cm-notification__link")

    render_inline(described_class.new(title: "Export ready"))
    expect(page).to have_no_css("a.cm-notification__link")
  end

  it "passes autohide and delay to Bootstrap and merges html attributes" do
    render_inline(described_class.new(title: "Pinned", autohide: false, delay: 500, class: "show", data: {notification_id: 7}))

    expect(page).to have_css(".toast.cm-notification--info.show[data-bs-autohide='false'][data-bs-delay='500'][data-notification-id='7']")
  end

  it "rejects unknown types" do
    expect { described_class.new(title: "X", type: :purple) }.to raise_error(ArgumentError, /type must be one of/)
  end

  it "builds from a notification" do
    notification = CmNotification.new(id: 3, title: "Report ready", level: :warning, link: "/cm_admin", link_text: "Open")
    render_inline(described_class.from_notification(notification))

    expect(page).to have_css(".toast.cm-notification--warning[data-notification-id='3']")
    expect(page).to have_link("Open", href: "/cm_admin")
  end
end
