require "rails_helper"

RSpec.describe "Action authorization", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Confidential form") }

  def get_drawer(action_name, **params)
    get "/catalyst/demo_forms/fetch_drawer", params: {action_name:, ar_object_id: demo_form.id, **params}
  end

  def get_row_actions = get("/catalyst/demo_forms/#{demo_form.id}/row_actions", headers: turbo_stream)

  def get_modal(action_name) = get("/catalyst/demo_forms/#{demo_form.id}/custom_action_modal/#{action_name}", headers: turbo_stream)

  def post_comment(record)
    post "/catalyst/ct_comments/create",
      params: {ct_comment: {content: "Hello", commentable_type: record.class.name, commentable_id: record.id}}
  end

  context "when the role has no permissions" do
    let!(:user) { catalyst_sign_in(role: catalyst_role) }

    %w[show edit new].each do |action_name|
      it "denies the #{action_name} drawer" do
        get_drawer(action_name)

        expect(response).to redirect_to("/catalyst/access-denied")
        expect(response.body).not_to include("Confidential form")
      end
    end

    it "denies the row actions" do
      get_row_actions

      expect(response).to have_http_status(:forbidden)
    end

    %w[archive destroy].each do |action_name|
      it "denies the #{action_name} modal" do
        get_modal(action_name)

        expect(response).to have_http_status(:forbidden)
      end
    end

    it "denies a comment" do
      expect { post_comment(demo_form) }.not_to change(Catalyst::Comment, :count)

      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "denies a collection action declared inside index" do
      action = Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name: "filtered_count")
      allow(action).to receive(:parent).and_return("index")

      get "/catalyst/demo_forms/filtered_count"

      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "resolves the policy scope to no records" do
      allow(Current).to receive(:user).and_return(user)
      Catalyst::Authorization.load_permissions(user)

      expect(Catalyst::Authorization.policy_scope("DemoForm", :index)).to be_empty
    end
  end

  context "when the role has the permission" do
    it "opens the drawers" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[show edit new]))

      %w[show edit].each do |action_name|
        get_drawer(action_name)
        expect(response.body).to include("Confidential form")
      end
      get_drawer(nil)
      expect(response).to have_http_status(:ok)
    end

    it "opens only the modal the role was granted" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[archive]))
      demo_form.update!(status: :published)

      get_modal("archive")
      expect(response).to have_http_status(:ok)
      get_modal("destroy")
      expect(response).to have_http_status(:forbidden)
    end

    it "lists the row actions without the index permission, as for a table inside a tab" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[edit]))

      get_row_actions

      expect(response.body).to include("/catalyst/demo_forms/#{demo_form.id}/edit")
    end
  end

  context "when the role has the permission but the record is outside its scope" do
    let(:leave_request) { FactoryBot.create(:leave_request) }

    before do
      catalyst_sign_in(role: catalyst_role(LeaveRequest => {show: :user_only, edit: :user_only, destroy: :user_only, history: :all}))
    end

    it "returns a 404 for the page, drawer, history, row actions and modal" do
      paths = [leave_request.id, "fetch_drawer?action_name=show&ar_object_id=#{leave_request.id}", "#{leave_request.id}/history",
        "#{leave_request.id}/row_actions", "#{leave_request.id}/custom_action_modal/destroy"]

      paths.each do |path|
        catalyst_request(:get, "/catalyst/leave_requests/#{path}", headers: turbo_stream)
        expect(response).to have_http_status(:not_found), "#{path} returned #{response.status}"
      end
    end

    it "returns a 404 for a modal even when the policy has a custom_action_modal? the role lacks" do
      stub_const("Catalyst::LeaveRequestPolicy", Class.new(Catalyst::LeaveRequestPolicy) { def custom_action_modal? = false })

      get "/catalyst/leave_requests/#{leave_request.id}/custom_action_modal/destroy", headers: turbo_stream

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the response to a denied request" do
    before { catalyst_sign_in(role: catalyst_role) }

    def get_show(**headers) = get("/catalyst/demo_forms/#{demo_form.id}", headers:)

    it "redirects a page request with a flash" do
      get_show

      expect(response).to redirect_to("/catalyst/access-denied")
      expect(flash[:alert]).to eq("You are not authorized to perform this action.")
    end

    it "returns a JSON message" do
      get_show("Accept" => "application/json")

      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).to eq("message" => "You are not authorized to perform this action.")
    end

    it "shows a toast for a Turbo Stream request, without leaving a flash for the next page" do
      get_show("Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml")

      expect(response).to have_http_status(:forbidden)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('target="ct-flash-container"', "You are not authorized to perform this action.")
      expect(flash).to be_empty
    end

    it "shows the message inside the requested Turbo Frame" do
      get_show("Turbo-Frame" => "index_records")

      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body.at_css("turbo-frame#index_records").text).to eq("You are not authorized to perform this action.")
    end

    [{"X-Requested-With" => "XMLHttpRequest", "Accept" => "text/html, */*; q=0.01"}, {"Accept" => "*/*"}].each do |headers|
      it "returns an empty 403 for a background request with #{headers}" do
        get_show(**headers)

        expect(response).to have_http_status(:forbidden)
        expect(response.body).to be_empty
      end
    end
  end

  describe "the row actions button on a tab's cards" do
    let(:constants_tab) { Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name: "constants") }

    before do
      demo_form.constants << FactoryBot.create(:constant)
      allow(constants_tab).to receive(:view_type).and_return(:card)
      without_partial_double_verification { allow_any_instance_of(Constant).to receive(:profile_picture) }
    end

    {history: false, edit: true}.each do |permission, shown|
      it "is #{"not " unless shown}offered to a role with only #{permission} on the listed model" do
        catalyst_sign_in(role: catalyst_role(DemoForm => %i[show constants], Constant => [permission]))

        get "/catalyst/demo_forms/#{demo_form.id}/constants"

        expect(response.parsed_body.css(".item-card").size).to eq(1)
        expect(response.parsed_body.css("[data-controller='row-actions']").any?).to be(shown)
      end
    end
  end

  it "returns a 404 for an unknown drawer or modal action" do
    catalyst_sign_in

    get_drawer("destroy")
    expect(response).to have_http_status(:not_found)
    get_modal("unknown")
    expect(response).to have_http_status(:not_found)
  end

  describe "comments" do
    let!(:ticket) { Catalyst::SupportTicket.insert({name: "Ticket", created_at: Time.current, updated_at: Time.current}).then { Catalyst::SupportTicket.last } }

    it "saves a comment with the record's show and comments permissions" do
      user = catalyst_sign_in(role: catalyst_role(Catalyst::SupportTicket => %i[show comments]))

      expect { post_comment(ticket) }.to change(ticket.comments, :count).by(1)
      expect(ticket.comments.last.commenter).to eq(user)
    end

    it "looks the record up once per comment" do
      catalyst_sign_in(role: catalyst_role(Catalyst::SupportTicket => %i[show comments]))
      expect(Catalyst::Authorization).to receive(:find_commentable!).once.and_call_original

      post_comment(ticket)
    end

    it "saves a comment sent with an STI subclass name under the admin model's class" do
      stub_const("UrgentTicket", Class.new(Catalyst::SupportTicket))
      catalyst_sign_in(role: catalyst_role(Catalyst::SupportTicket => %i[show comments]))

      expect { post_comment(UrgentTicket.find(ticket.id)) }.to change(ticket.comments, :count).by(1)
    end

    it "denies a comment without the comments permission" do
      catalyst_sign_in(role: catalyst_role(Catalyst::SupportTicket => %i[show]))

      expect { post_comment(ticket) }.not_to change(Catalyst::Comment, :count)
      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "denies a comment on a record outside the show scope" do
      catalyst_sign_in(role: catalyst_role(Catalyst::SupportTicket => %i[comments]))

      expect { post_comment(ticket) }.not_to change(Catalyst::Comment, :count)
      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "denies a comment on a class that isn't an admin model" do
      catalyst_sign_in

      expect { post "/catalyst/ct_comments/create", params: {ct_comment: {content: "x", commentable_type: "Kernel", commentable_id: 1}} }
        .not_to change(Catalyst::Comment, :count)
      expect(response).to redirect_to("/catalyst/access-denied")
    end
  end

  describe "fetch_options" do
    let(:config) { Catalyst::Models::FetchConfig.new(model: "User", title_method: :email) }

    def token_for(user)
      allow(Current).to receive(:user).and_return(user)
      config.signed_payload.tap { allow(Current).to receive(:user).and_call_original }
    end

    it "accepts the user's own token until it expires" do
      token = token_for(catalyst_sign_in)

      get "/catalyst/fetch_options", params: {config: token}
      expect(response).to have_http_status(:ok)

      travel_to(2.days.from_now) { get "/catalyst/fetch_options", params: {config: token} }
      expect(response).not_to have_http_status(:ok)
    end

    it "rejects a token signed for another user" do
      token = token_for(FactoryBot.create(:user))
      catalyst_sign_in

      get "/catalyst/fetch_options", params: {config: token}

      expect(response).to have_http_status(:not_found)
    end
  end
end
