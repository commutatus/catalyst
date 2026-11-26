require "rails_helper"

RSpec.describe "DemoForm pages", type: :request do
  let!(:user) { cm_admin_sign_in }
  let!(:demo_forms) do
    %w[Alpha Bravo Charlie Delta Echo].map { |prefix| FactoryBot.create(:demo_form, name: "#{prefix} Record") }
  end
  let(:demo_form) { demo_forms.first }

  describe "index" do
    it "lists the demo forms" do
      index = cm_admin_index(DemoForm)

      expect(index.response).to have_http_status(:ok)
      expect(index).to include_records(demo_forms)
    end

    it "filters them by search" do
      expect(cm_admin_index(DemoForm, search: demo_form.name)).to list_records(demo_form)
    end

    context "query counts", :render_views do
      render_views

      it "issues at most one cm_permissions query and no per-row scope checks" do
        queries = count_queries { get :index, params: default_params }

        permission_queries = queries.count { |payload| payload[:sql] =~ /cm_permissions/i }
        row_scope_queries = queries.count do |payload|
          payload[:sql] =~ /SELECT 1 AS one.*"demo_forms"\."id" =/i
        end

        expect(permission_queries).to be <= 1
        expect(row_scope_queries).to eq(0)
      end
    end
  end

  describe "create" do
    it "creates the demo form and redirects to its show page" do
      attributes = FactoryBot.attributes_for(:demo_form, user_id: user.id).slice(:name, :age, :user_id)
      result = cm_admin_create(DemoForm, attributes)

      expect(result).to create_record(DemoForm).with(name: attributes[:name], age: attributes[:age], user:)
      expect(result.response).to redirect_to(cm_admin_path(DemoForm, :show, result.record))
    end
  end

  describe "update" do
    it "updates the demo form" do
      result = cm_admin_update(demo_form, name: "New Name")

      expect(result).to succeed
      expect(result.response).to have_http_status(:found)
      expect(demo_form.reload.name).to eq("New Name")
    end
  end

  describe "show" do
    it "shows the demo form" do
      show = cm_admin_show(demo_form)

      expect(show.response).to have_http_status(:ok)
      expect(show).to have_field(:name).with_value(demo_form.name)
    end
  end

  describe "destroy" do
    it "deletes the demo form" do
      expect { delete cm_admin_path(DemoForm, :destroy, demo_form) }.to change(DemoForm, :count).by(-1)

      expect(response).to have_http_status(:found)
      expect(DemoForm.exists?(demo_form.id)).to be_falsey
    end
  end
end
