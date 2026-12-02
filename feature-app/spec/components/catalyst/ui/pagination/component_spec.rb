require "rails_helper"

RSpec.describe Catalyst::UI::Pagination::Component do
  let(:pagy) { Pagy.new(count: 45, page: 2, items: 20) }

  it "renders the count text and a link per page" do
    render_inline(described_class.new(pagy:))

    expect(page).to have_css(".pagination-bar .count-text", text: "Showing 21 to 40 out of 45")
    expect(page).to have_css("nav.pagination-actions a.btn-ghost.active", text: "2")
    expect(page).to have_css("nav.pagination-actions a[aria-label='previous']")
    expect(page).to have_css("nav.pagination-actions a[aria-label='next']")
  end

  it "suffixes the total with + when it is a planner estimate" do
    estimated = Pagy.new(count: 60_000, page: 1, items: 20, estimated_count: true)
    render_inline(described_class.new(pagy: estimated))

    expect(page).to have_css(".count-text", text: "Showing 1 to 20 out of 60,000+")
  end

  it "targets the given turbo frame from the pager links" do
    render_inline(described_class.new(pagy:, turbo_frame: "dashboard_records"))

    expect(page).to have_css("nav.pagination-actions a[data-turbo-frame='dashboard_records']", minimum: 1)
    expect(page).to have_no_css("a[data-turbo-frame='index_records']")
  end

  it "defaults the pager links to the index_records frame" do
    render_inline(described_class.new(pagy:))

    expect(page).to have_css("nav.pagination-actions a[data-turbo-frame='index_records']", minimum: 1)
  end

  it "pushes a history entry for page frames" do
    render_inline(described_class.new(pagy:))

    expect(page).to have_css("nav.pagination-actions a[data-turbo-action='advance']", minimum: 1)
  end

  it "reloads dashboard widget frames in place without pushing history" do
    render_inline(described_class.new(pagy:, turbo_frame: "dashboard_widget_abc12345"))

    expect(page).to have_css("nav.pagination-actions a[data-turbo-frame='dashboard_widget_abc12345']", minimum: 1)
    expect(page).to have_no_css("nav.pagination-actions a[data-turbo-action='advance']")
  end

  it "marks the selected page size in the per-page dropdown" do
    render_inline(described_class.new(pagy:, per_page: 50, storage_key: "BlogPost:index"))

    expect(page).to have_css("[data-controller='index-preference'][data-storage-key='BlogPost:index']")
    expect(page).to have_css("[data-section='per-page-dropdown']", text: "50 / Page")
    expect(page).to have_css("a.menu-item.active[data-per-page='50']")
  end

  it "renders only the per-page dropdown without a pagy object" do
    render_inline(described_class.new)

    expect(page).to have_css(".pagination-bar [data-section='per-page-dropdown']")
    expect(page).to have_no_css(".count-text")
    expect(page).to have_no_css("nav.pagination-actions")
  end

  it "renders the playground preview" do
    render_preview(:playground, from: Catalyst::UI::Pagination::ComponentPreview)

    expect(page).to have_css(".pagination-bar .count-text", text: "Showing 41 to 60 out of 235")
  end

  it "reloads only its own frame when embedded" do
    with_request_url "/catalyst/fetch_options?config=x&search=a" do
      render_inline(described_class.new(pagy:, turbo_frame: "post_ids_table_select", embedded: true))
    end

    expect(page).to have_no_css("[data-controller='index-preference'], [data-behaviour='ct-per-page'], [data-turbo-action]")
    expect(page).to have_css("a.menu-item[data-turbo-frame='post_ids_table_select'][href*='per_page=50'][href*='search=a']",
      visible: :all)
  end
end
