require "rails_helper"

RSpec.describe "Tutorials page", type: :request do
  def visit_tutorials
    catalyst_request(:get, "/catalyst/tutorials")
    follow_redirect! while response.redirect?
    response.body
  end

  it "lists every tour, grouped by category, with a link that starts it" do
    catalyst_sign_in

    body = visit_tutorials
    expect(body).to include("The basics", "Features")
    expect(body).to include("Saved Views", "Roles &amp; Permissions")
    expect(body).to include('href="/catalyst/ct_roles?ct_tour=saved-views"')
    expect(body).to include("Start tour", "2 steps")
  end

  it "marks the tours the user finished" do
    user = catalyst_sign_in
    Catalyst::OnboardingProgress.create!(owner: user, key: "saved-views", completed_at: 1.day.ago)

    expect(visit_tutorials).to include("Completed", "Take it again")
  end

  it "leaves out tours of pages the user can't open" do
    catalyst_sign_in(role: Catalyst::Testing.create_role)

    body = visit_tutorials
    expect(body).not_to include("ct_tour=")
    expect(body).to include("No tutorials yet.")
    expect(body).not_to include("ct-sidebar__tutorials")
  end

  it "links to the page from the sidebar" do
    catalyst_sign_in

    expect(visit_tutorials).to include('class="ct-sidebar__tutorials" href="/catalyst/tutorials"')
  end
end
