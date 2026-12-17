require "rails_helper"

RSpec.describe "Namespaced models (Billing::Invoice)", type: :request do
  include Warden::Test::Helpers

  let(:invoice_model) { Catalyst::Model.find_by(name: "Billing::Invoice") }
  let(:ct_role) { FactoryBot.create(:ct_role) }
  let(:user) { FactoryBot.create(:user, ct_role:) }
  let!(:invoice) { FactoryBot.create(:billing_invoice, number: "INV-0001", customer_name: "Acme Ltd") }

  def grant(model_name, *actions)
    ct_role.update_permissions(model_name => actions.index_with { {"is_checked" => "1", "scope_name" => "all"} })
    ct_role.ct_permissions.reset
  end

  before { login_as(user, scope: :user) }

  describe "derived names" do
    it "folds the namespace into route, route helper and generated class names" do
      expect(invoice_model).to have_attributes(singular_route_key: "billing_invoice", route_key: "billing_invoices",
        constant_name: "BillingInvoice")
      expect(Catalyst::BillingInvoiceController.superclass).to eq(Catalyst::ResourceController)
      expect(Catalyst::BillingInvoicePolicy).to be < ApplicationPolicy
      expect(Catalyst::Engine.routes.url_helpers.ct_index_billing_invoice_path).to eq("/catalyst/billing_invoices")
    end

    it "leaves the names of models without a namespace unchanged" do
      ct_role_model = Catalyst::Model.find_by(name: "Catalyst::Role")

      expect(ct_role_model).to have_attributes(singular_route_key: "ct_role", route_key: "ct_roles", constant_name: "CtRole")
      expect(Catalyst::Engine.routes.url_helpers.ct_index_ct_role_path).to eq("/catalyst/ct_roles")
      expect(Catalyst::CtRolePolicy).to be < ApplicationPolicy
    end
  end

  describe "naming rules" do
    it "keeps the URL of uncountable names, without Rails' _index suffix" do
      expect(Catalyst::Model.route_key_for("Equipment")).to eq("equipment")
      expect(Catalyst::Model.singular_route_key_for("Equipment")).to eq("equipment")
    end
  end

  describe "naming rules" do
    it "keeps the URL of uncountable names, without Rails' _index suffix" do
      expect(Catalyst::Model.route_key_for("Equipment")).to eq("equipment")
      expect(Catalyst::Model.singular_route_key_for("Equipment")).to eq("equipment")
    end
  end

  describe "index" do
    before { grant("Billing::Invoice", "index", "show", "edit", "destroy", "mark_paid") }

    it "lists the records" do
      get "/catalyst/billing_invoices"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Invoices", "INV-0001", "Acme Ltd")
    end

    it "filters by search" do
      FactoryBot.create(:billing_invoice, number: "INV-0002", customer_name: "Globex")

      get "/catalyst/billing_invoices", params: {filters: Catalyst::Utils.encode_filter_params({search: "Globex"})}

      expect(response.body).to include("INV-0002")
      expect(response.body).not_to include("INV-0001")
    end

    it "renders the row actions" do
      get "/catalyst/billing_invoices/#{invoice.id}/row_actions", params: {referrer: "/catalyst/billing_invoices"},
        headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Mark as Paid", "/catalyst/billing_invoices/#{invoice.id}/edit")
    end
  end

  describe "show" do
    before { grant("Billing::Invoice", "index", "show", "line_items") }

    it "renders the record" do
      get "/catalyst/billing_invoices/#{invoice.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("INV-0001", "Invoice details", "Line Items")
    end

    it "lists namespaced associated records in a tab" do
      grant("Billing::LineItem", "index", "show")
      FactoryBot.create(:billing_line_item, invoice:, description: "Design work")

      get "/catalyst/billing_invoices/#{invoice.id}/line_items"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Design work")
    end
  end

  describe "create, update and destroy" do
    before { grant("Billing::Invoice", "index", "show", "new", "edit", "destroy") }

    it "renders the new form with the namespaced param key" do
      get "/catalyst/billing_invoices/new"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Add Invoice", 'name="billing_invoice[number]"')
    end

    it "creates a record" do
      expect {
        post "/catalyst/billing_invoices", params: {billing_invoice: {number: "INV-0100", customer_name: "Initech"}}
      }.to change(Billing::Invoice, :count).by(1)

      expect(response).to redirect_to("/catalyst/billing_invoices/#{Billing::Invoice.last.id}")
    end

    it "renders the edit form and updates the record" do
      get "/catalyst/billing_invoices/#{invoice.id}/edit"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Edit Invoice")

      patch "/catalyst/billing_invoices/#{invoice.id}", params: {billing_invoice: {customer_name: "Acme Group"}}

      expect(invoice.reload.customer_name).to eq("Acme Group")
    end

    it "destroys a record" do
      expect { delete "/catalyst/billing_invoices/#{invoice.id}" }.to change(Billing::Invoice, :count).by(-1)
    end
  end

  describe "custom actions" do
    before { grant("Billing::Invoice", "index", "show", "mark_paid") }

    it "runs a member action" do
      patch "/catalyst/billing_invoices/#{invoice.id}/mark_paid"

      expect(invoice.reload).to be_paid
    end
  end

  describe "permissions" do
    it "denies access without a permission" do
      get "/catalyst/billing_invoices"

      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "lists the model on the role permissions page" do
      grant("Catalyst::Role", "index", "show", "permissions")

      get "/catalyst/ct_roles/#{ct_role.id}/permissions"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Billing Invoice")
    end
  end

  describe "history" do
    before { grant("Billing::Invoice", "index", "show", "history") }

    it "renders the record's history" do
      invoice.update!(customer_name: "Acme Group")

      get "/catalyst/billing_invoices/#{invoice.id}/history"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Acme Group")
    end
  end

  describe "saved views" do
    before { grant("Billing::Invoice", "index") }

    it "saves a view and reopens the index with it" do
      ct_page_view = {name: "Unpaid", ar_model_name: "Billing::Invoice", associated_ar_model_name: "", visible_columns: '["number"]'}
      post "/catalyst/billing_invoices/ct_page_views", params: {ct_page_view:},
        headers: {"Referer" => "http://www.example.com/catalyst/billing_invoices"}

      page_view = Catalyst::PageView.find_by!(ar_model_name: "Billing::Invoice", name: "Unpaid")
      expect(response).to redirect_to(%r{/catalyst/billing_invoices\?.*current_ct_page_view_id=#{page_view.id}})

      get "/catalyst/billing_invoices", params: {current_ct_page_view_id: page_view.id}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Unpaid", "/catalyst/billing_invoices/ct_page_views/#{page_view.id}")
    end
  end

  describe "global search" do
    before do
      grant("Billing::Invoice", "index", "show")
      allow(Catalyst.config).to receive(:global_search_models).and_return([Billing::Invoice])
    end

    it "links matching records to their pages" do
      get "/catalyst/global_search", params: {q: "INV-0001"}, headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("/catalyst/billing_invoices/#{invoice.id}", "Billing Invoice")
    end

    it "suggests the model by its display name" do
      get "/catalyst/global_search", params: {q: "Billing"}, headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response.body).to include('href="/catalyst/billing_invoices"', "Billing Invoices")
    end
  end

  describe "export" do
    before do
      grant("Billing::Invoice", "index")
      allow(Rails.application.credentials).to receive(:[]).and_call_original
      allow(Rails.application.credentials).to receive(:[]).with(:be_url).and_return("https://admin.example.com")
      Current.user = user
      Catalyst::Authorization.load_permissions(user)
    end

    it "writes the records to a spreadsheet" do
      export = FactoryBot.build(:ct_file_export, associated_model_name: "Billing::Invoice", exported_by: user,
        params: {class_name: "Billing::Invoice", action_name: "index", columns: %w[_record_url number customer_name]})

      path = export.generate_excel
      rows = Roo::Excelx.new(path).sheet(0).to_a

      expect(File.basename(path)).to start_with("BillingInvoice_data_")
      expect(rows.flatten).to include("INV-0001", "Acme Ltd")
      expect(rows.flatten.grep(%r{/catalyst/billing_invoices/#{invoice.id}})).to be_present
    ensure
      File.delete(path) if path && File.exist?(path)
    end
  end

  describe "MCP tools" do
    include McpHelpers

    before do
      allow(Catalyst::Authorization).to receive(:policy_scope) { |name, _action, relation = nil, **| (relation || name.constantize).all }
      allow(Catalyst::Authorization).to receive(:authorize!)
    end

    it "names the tools after the folded model name" do
      names = Catalyst::Mcp::Tools::Base.build_for(invoice_model).map(&:tool_name)

      expect(names).to contain_exactly("billing_invoice_list", "billing_invoice_get", "billing_invoice_aggregate",
        "billing_invoice_create", "billing_invoice_update")
    end

    it "lists, gets, aggregates, creates and updates records" do
      expect(call_mcp_tool("billing_invoice", "list")["data"].map { |record| record["number"] }).to eq(["INV-0001"])
      expect(call_mcp_tool("billing_invoice", "get", id: invoice.id)["number"]).to eq("INV-0001")
      expect(call_mcp_tool("billing_invoice", "aggregate", function: "count")["result"]).to eq(1)

      call_mcp_tool("billing_invoice", "create", number: "INV-0200", customer_name: "Umbrella")
      expect(Billing::Invoice.find_by(number: "INV-0200")).to be_present

      call_mcp_tool("billing_invoice", "update", id: invoice.id, customer_name: "Acme Group")
      expect(invoice.reload.customer_name).to eq("Acme Group")
    end

    it "lists the model with its folded slug" do
      role = Catalyst::Testing::Roles.build(Billing::Invoice => %i[index])
      allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, ct_role: role))
      slugs = JSON.parse(Catalyst::Mcp::Tools::Global::ListModelsTool.call.content.first[:text])["models"].map { |model| model["slug"] }

      expect(slugs).to include("billing_invoice")
    end
  end

  describe "duplicate names" do
    it "refuses a model whose folded name is already taken" do
      stub_const("BillingInvoice", Class.new(ApplicationRecord) { self.table_name = "billing_invoices" })

      expect { Catalyst.initialize_model(BillingInvoice) {} }
        .to raise_error(Catalyst::Error, /BillingInvoice and Billing::Invoice both map to the admin name billing_invoice/)
      expect(Catalyst::Model.find_by(name: "BillingInvoice")).to be_nil
    end

    it "refuses MCP tools with the same name" do
      tool = Struct.new(:tool_name, :ct_model, :name)
      allow(Catalyst::Mcp::Tools::Base).to receive(:build_for)
        .and_return([tool.new("billing_invoice_list", invoice_model, nil), tool.new("billing_invoice_list", invoice_model, nil)])

      expect { Catalyst::Mcp::Server.build_tools! }
        .to raise_error(Catalyst::Error, /MCP tool names must be unique: billing_invoice_list/)
    end
  end
end
