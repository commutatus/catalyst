require "rails_helper"

RSpec.describe "display_if and default_scopes", type: :request do
  include McpHelpers

  let!(:user) { catalyst_sign_in }
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }
  let!(:draft) { FactoryBot.create(:demo_form, name: "Draft form", status: :draft, age: 31, email: "draft@example.com", user:) }
  let!(:published) { FactoryBot.create(:demo_form, name: "Published form", status: :published, age: 42, email: "published@example.com", user:) }

  before do
    Current.user = user
    Catalyst::Authorization.load_permissions(user)
  end

  RSpec::Matchers.define_negated_matcher :exclude, :include

  # CI seeds the test databases, so the table already holds other forms.
  def published_ids = DemoForm.where(status: :published).ids

  def action(name) = ct_model.find_action(name)

  def column(name) = ct_model.available_fields[:index].find { |entry| entry.field_name == name }

  def hide_column(name) = allow(column(name)).to receive(:display_if).and_return(->(viewer) { viewer != user })

  def hide_action(name) = allow(action(name)).to receive(:display_if).and_return(->(record) { record != draft })

  def export_rows(columns: %w[id name email])
    export = FactoryBot.build(:ct_file_export, associated_model_name: "DemoForm", exported_by: user,
      params: {class_name: "DemoForm", action_name: "index", columns:})
    path = export.generate_excel
    Roo::Excelx.new(path).sheet(0).to_a
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  def mcp(action_name, **args) = call_mcp_tool("demo_form", action_name, **args)

  describe "a column hidden from the user" do
    it "is left out of the export" do
      hide_column(:email)

      header, *rows = export_rows
      expect(header).to eq(%w[Id Name])
      expect(rows).to match_array(DemoForm.pluck(:id, :name)).and include([draft.id, "Draft form"])
    end

    it "stays out when the export falls back to every column" do
      hide_column(:email)

      expect(export_rows(columns: %w[email]).flatten).to include("Draft form").and exclude("draft@example.com")
    end

    it "is left out of the export when it is the id" do
      hide_column(:id)

      expect(export_rows.first).to eq(%w[Name Email])
    end

    it "is exported for a user who may see it" do
      allow(column(:email)).to receive(:display_if).and_return(->(viewer) { viewer == user })

      expect(export_rows.first).to include("Email")
    end

    it "is not offered in the export dialog" do
      hide_column(:email)
      helper = ApplicationController.helpers.extend(Catalyst::ViewHelpers)

      [nil, ct_model.available_fields[:index]].each do |columns|
        dialog = helper.checkbox_row(ct_model, :index, columns)
        expect(dialog).to include('value="name"').and exclude('value="email"')
      end
    end

    it "is left out of the MCP list" do
      hide_column(:email)

      expect(mcp("list")["data"]).to all(include("name").and(exclude("email")))
    end

    it "can't be used in the MCP aggregate" do
      hide_column(:email)
      expect(mcp("aggregate", function: "count", group_by: "email")["error"]).to eq("ArgumentError")

      age = Catalyst::Models::Column.new(:age, display_if: ->(_) { false })
      allow(ct_model).to receive(:available_fields).and_return(ct_model.available_fields.merge(index: [age]))
      expect(mcp("aggregate", function: "max", column: "age")["error"]).to eq("ArgumentError")
    end
  end

  it "leaves show fields and sections hidden for the record out of MCP get" do
    draft.update!(is_active: false, price: 10)
    published.update!(is_active: true, price: 20)

    expect(mcp("get", id: draft.id.to_s)).to exclude("price", "is_active")
    expect(mcp("get", id: published.id.to_s)).to include("price" => 20.0, "is_active" => true)
  end

  describe "an action hidden for the record" do
    it "does not run a member action" do
      put "/catalyst/demo_forms/#{draft.id}/archive"

      expect(response).to redirect_to("/catalyst/access-denied")
      expect(draft.reload).to be_draft
    end

    it "runs a member action the record is offered" do
      put "/catalyst/demo_forms/#{published.id}/archive"

      expect(published.reload).to be_archived
    end

    it "does not open the modal" do
      get "/catalyst/demo_forms/#{draft.id}/custom_action_modal/archive", headers: turbo_stream

      expect(response).to have_http_status(:forbidden)
    end

    it "treats a condition that raises as not offered", catalyst_errors: :allow do
      allow(action("archive")).to receive(:display_if).and_return(->(_) { raise "broken" })

      put "/catalyst/demo_forms/#{published.id}/archive"

      expect(published.reload).to be_published
    end

    it "does not edit or update the record" do
      hide_action("edit")

      get "/catalyst/demo_forms/#{draft.id}/edit"
      expect(response).to redirect_to("/catalyst/access-denied")

      get "/catalyst/demo_forms/fetch_drawer", params: {action_name: "edit", ar_object_id: draft.id}
      expect(response).to redirect_to("/catalyst/access-denied")

      patch "/catalyst/demo_forms/#{draft.id}", params: {demo_form: {name: "Renamed"}}
      expect(response).to redirect_to("/catalyst/access-denied")

      expect(mcp("update", id: draft.id.to_s, name: "Renamed")["error"]).to eq("Forbidden")
      expect(draft.reload.name).to eq("Draft form")
    end

    it "does not destroy the record" do
      hide_action("destroy")

      expect { delete "/catalyst/demo_forms/#{draft.id}" }.not_to change(DemoForm, :count)
      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "does not run a hidden bulk action" do
      allow(action("bulk_approve")).to receive(:display_if).and_return(->(_) { false })

      catalyst_run_bulk(DemoForm, :bulk_approve, [draft])

      expect(draft.reload).to be_draft
    end

    it "copies the form page's condition to its submit action" do
      condition = ->(_) { false }
      builder = Object.new.extend(Catalyst::Models::DslMethod)
      builder.instance_variable_set(:@available_actions, [])
      builder.instance_variable_set(:@action, Catalyst::Models::CustomAction.new(name: "review", display_if: condition))
      builder.send(:generate_update_action, "review", ":id/review", :post, nil, "member", ->(_) {}, ->(_, _) {}) {}

      expect(builder.instance_variable_get(:@available_actions).first).to have_attributes(name: "review_update", display_if: condition)
    end
  end

  describe "a transition's display_if" do
    let!(:claim) { FactoryBot.create(:expense_claim, user:) }
    let(:transition) { ExpenseClaim.state_machines[:status].admin_actions.find { |entry| entry.to == :submitted } }

    before { allow(transition).to receive(:options).and_return(transition.options.merge(display_if: ->(record) { record != claim })) }

    it "is checked for each record of a bulk transition" do
      other = FactoryBot.create(:expense_claim, user:)

      catalyst_run_bulk(ExpenseClaim, :bulk_status_to_submitted, [claim, other])

      expect(claim.reload).to be_draft
      expect(other.reload).to be_submitted
    end
  end

  describe "a record outside default_scopes" do
    before { allow(ct_model).to receive(:default_scopes).and_return([:published]) }

    it "is left out of the export" do
      expect(export_rows.flatten).to include("Published form").and exclude("Draft form")
    end

    it "is left out of the MCP read tools" do
      expect(mcp("list")["data"].pluck("id")).to match_array(published_ids)
      expect(mcp("aggregate", function: "count")["result"]).to eq(published_ids.size)
      expect(mcp("get", id: draft.id.to_s)["error"]).to eq("Record not found")
      expect(mcp("get", id: published.id.to_s)["id"]).to eq(published.id)
    end

    it "can't be updated through MCP" do
      expect(mcp("update", id: draft.id.to_s, name: "Renamed")["error"]).to eq("Record not found")
      expect(draft.reload.name).to eq("Draft form")
    end

    it "is not found by the record pages and actions" do
      %i[show edit approve destroy].each do |name|
        expect(catalyst_access(DemoForm, name, draft, as: user)).to eq(:not_found), "#{name} was reachable"
      end
      expect(draft.reload).to have_attributes(name: "Draft form", status: "draft")
    end

    it "is not found by an update" do
      expect {
        patch "/catalyst/demo_forms/#{draft.id}", params: {demo_form: {name: "Renamed"}}
      }.to raise_error(ActiveRecord::RecordNotFound)
      expect(draft.reload.name).to eq("Draft form")
    end

    it "can't be picked for a bulk action" do
      catalyst_run_bulk(DemoForm, :bulk_approve, [draft])

      expect(draft.reload).to be_draft
    end

    it "lets an edit move a record out of them" do
      leave_type_model = Catalyst::Model.find_by(name: "LeaveType")
      allow(leave_type_model).to receive_messages(default_scopes: [:active], additional_permitted_fields: [:status])
      leave_type = FactoryBot.create(:leave_type, status: :active)

      patch "/catalyst/leave_types/#{leave_type.id}", params: {leave_type: {status: "disabled"}}

      expect(leave_type.reload).to be_disabled
    end
  end

  it "returns no records when the stored permission scope is not declared", catalyst_errors: :allow do
    user.ct_role.ct_permissions.find_by!(ar_model_name: "DemoForm", action_name: "index").update_columns(scope_name: "delete_all")
    Catalyst::Authorization.load_permissions(user.reload)

    expect { expect(Catalyst::Authorization.records_for("DemoForm", :index)).to be_empty }.not_to change(DemoForm, :count)
  end

  it "applies the index action's own scopes to the export and the MCP listing tools" do
    allow(action("index")).to receive(:scopes).and_return([:published])

    expect(export_rows.flatten).to include("Published form").and exclude("Draft form")
    expect(mcp("list")["data"].pluck("id")).to match_array(published_ids)
    expect(mcp("aggregate", function: "count")["result"]).to eq(published_ids.size)
    expect(mcp("get", id: draft.id.to_s)["id"]).to eq(draft.id)
  end
end
