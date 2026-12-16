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
    before { catalyst_sign_in(role: catalyst_role) }

    %w[show edit new].each do |action_name|
      it "denies the #{action_name} drawer" do
        get_drawer(action_name)

        expect(response).to redirect_to("/catalyst/access-denied")
        expect(response.body).not_to include("Confidential form")
      end
    end

    it "denies the row actions" do
      get_row_actions

      expect(response).to redirect_to("/catalyst/access-denied")
    end

    %w[archive destroy].each do |action_name|
      it "denies the #{action_name} modal" do
        get_modal(action_name)

        expect(response).to redirect_to("/catalyst/access-denied")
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
      get "/catalyst/access-denied"
      user = User.last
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

      get_modal("archive")
      expect(response).to have_http_status(:ok)
      get_modal("destroy")
      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "lists the row actions without the index permission, as for a table inside a tab" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[edit]))

      get_row_actions

      expect(response.body).to include("/catalyst/demo_forms/#{demo_form.id}/edit")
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
