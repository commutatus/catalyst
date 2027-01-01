require "rails_helper"

RSpec.describe "Redirects from the old /cm_admin mount path", type: :request do
  it "redirects the mount root to /catalyst" do
    get "/cm_admin"

    expect(response).to have_http_status(:moved_permanently)
    expect(response).to redirect_to("http://www.example.com/catalyst")
  end

  it "redirects a nested path to the same path under /catalyst" do
    get "/cm_admin/demo_forms/12/edit"

    expect(response).to redirect_to("http://www.example.com/catalyst/demo_forms/12/edit")
  end

  it "preserves the query string" do
    get "/cm_admin/demo_forms?page=2&filters[status]=active"

    expect(response).to redirect_to("http://www.example.com/catalyst/demo_forms?page=2&filters[status]=active")
  end

  it "keeps the format extension" do
    get "/cm_admin/demo_forms.json?page=2"

    expect(response).to redirect_to("http://www.example.com/catalyst/demo_forms.json?page=2")
  end

  it "leaves paths that only start with the old name alone" do
    expect { get "/cm_admin_other" }.to raise_error(ActionController::RoutingError)
  end
end
