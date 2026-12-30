require "rails_helper"

RSpec.describe "MCP custom and bulk action tools" do
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:tools) { Catalyst::Mcp::Tools::Base.build_for(ct_model) }
  let(:role) do
    Catalyst::Role.find_or_create_by(name: "MCP Action Role").tap do |r|
      r.update!(is_catalyst_ai_enabled: true)
    end
  end
  let(:user) { FactoryBot.create(:user, ct_role: role) }
  let(:permitted_actions) { %w[index show create update approve activate assign_user quick_edit bulk_approve bulk_status_update bulk_delete export_all filtered_count] }

  before do
    Current.reset
    Catalyst::Current.reset
    Catalyst::Permission.where(ct_role_id: role.id).destroy_all
    permitted_actions.each do |action|
      Catalyst::Permission.find_or_create_by(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    Current.user = user
    Catalyst::Current.user_permissions = role.ct_permissions
  end

  after do
    Current.reset
    Catalyst::Current.reset
  end

  def call_tool(tool_name, args)
    tool = tools.find { |t| t.tool_name == tool_name }
    response = tool.call(**args.symbolize_keys)
    [response, JSON.parse(response.content.first[:text])]
  end

  describe "tool registration" do
    it "builds one tool per opted-in custom and bulk action" do
      names = tools.map(&:tool_name)
      expect(names).to include("demo_form_approve", "demo_form_activate", "demo_form_assign_user",
        "demo_form_quick_edit", "demo_form_bulk_approve", "demo_form_bulk_status_update", "demo_form_bulk_delete")
    end

    it "does not build tools for actions that are not opted in" do
      expect(tools.map(&:tool_name)).not_to include("demo_form_archive", "demo_form_soft_delete")
    end

    it "exposes collection-route custom actions" do
      expect(ct_model.available_mcp_actions).to include(:export_all)
      expect(tools.map(&:tool_name)).to include("demo_form_export_all", "demo_form_filtered_count")
    end

    it "uses the action display name as the tool title and is not read-only" do
      tool = tools.find { |t| t.tool_name == "demo_form_bulk_status_update" }
      expect(tool.title_value).to eq("Update Status")
      expect(tool.annotations_value.read_only_hint).to be(false)
    end
  end

  describe "input schema" do
    it "exposes a required id and the custom action form fields" do
      schema = tools.find { |t| t.tool_name == "demo_form_assign_user" }.input_schema_value.to_h.deep_stringify_keys
      expect(schema["properties"].keys).to include("id", "user_id")
      expect(schema["required"]).to include("id")
      expect(schema["properties"]["user_id"]).to include("x-helper-method" => "select_options_for_user")
    end

    it "exposes record_ids, filters and the bulk action form fields" do
      schema = tools.find { |t| t.tool_name == "demo_form_bulk_status_update" }.input_schema_value.to_h.deep_stringify_keys
      expect(schema["properties"].keys).to include("record_ids", "filters", "status")
      expect(schema["properties"]["record_ids"]["type"]).to eq("array")
    end

    it "exposes filters but no id for collection custom actions" do
      schema = tools.find { |t| t.tool_name == "demo_form_export_all" }.input_schema_value.to_h.deep_stringify_keys
      expect(schema["properties"].keys).to include("filters")
      expect(schema["properties"].keys).not_to include("id")
      expect(schema["required"].to_a).not_to include("id")
    end

    it "leaves the search filter out of bulk and collection custom actions" do
      %w[demo_form_bulk_approve demo_form_export_all].each do |name|
        schema = tools.find { |t| t.tool_name == name }.input_schema_value.to_h.deep_stringify_keys
        filters = schema.dig("properties", "filters", "properties")
        expect(filters).to include("status")
        expect(filters).not_to include("search")
        expect(filters).not_to include("name")
      end
    end
  end

  describe "custom action tools" do
    let!(:record) { FactoryBot.create(:demo_form, status: "draft", user:) }

    it "runs the action code block and returns the record" do
      _, data = call_tool("demo_form_approve", "id" => record.id)

      expect(data["success"]).to be(true)
      expect(data["record"]["status"]).to eq("published")
      expect(record.reload.status).to eq("published")
    end

    it "passes form fields to the code block like the UI" do
      other_user = FactoryBot.create(:user)
      _, data = call_tool("demo_form_assign_user", "id" => record.id, "user_id" => other_user.id)

      expect(data["success"]).to be(true)
      expect(record.reload.user_id).to eq(other_user.id)
    end

    it "passes the form params key even when no form field values are given, like the UI" do
      call_tool("demo_form_assign_user", "id" => record.id)

      expect(ct_model.params[:demo_form]).to be_a(ActionController::Parameters)
      expect(ct_model.params[:demo_form].permit(:user_id).to_h).to eq({})
    end

    it "omits the form params key for actions without a form" do
      call_tool("demo_form_approve", "id" => record.id)

      expect(ct_model.params).not_to have_key(:demo_form)
    end

    it "is forbidden when the role lacks the action permission" do
      Catalyst::Permission.where(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: "approve").destroy_all

      response, data = call_tool("demo_form_approve", "id" => record.id)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Forbidden")
      expect(record.reload.status).to eq("draft")
    end

    it "is forbidden when display_if hides the action for that record" do
      record.update!(status: :published)

      response, data = call_tool("demo_form_approve", "id" => record.id)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Forbidden")
    end

    it "is not found when the record is outside the permission scope" do
      Catalyst::Permission.where(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: "approve")
        .update_all(scope_name: "own_scope")
      without_partial_double_verification do
        allow(DemoForm).to receive(:own_scope).and_return(DemoForm.none)
      end

      response, data = call_tool("demo_form_approve", "id" => record.id)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Record not found")
    end
  end

  describe "collection custom action tools" do
    let!(:records) { FactoryBot.create_list(:demo_form, 2, status: "draft", user:) }

    it "runs the code block on the scoped collection and returns its result" do
      _, data = call_tool("demo_form_export_all", {})

      expect(data["success"]).to be(true)
      expect(data["record"].size).to eq(DemoForm.count)
    end

    it "passes the filtered collection to the code block" do
      FactoryBot.create(:demo_form, :published, user:)

      _, data = call_tool("demo_form_filtered_count", "filters" => {"status" => ["draft"], "user_id" => user.id.to_s})

      expect(data["success"]).to be(true)
      expect(data["record"]["count"]).to eq(2)
    end

    it "is forbidden when the role lacks the action permission" do
      Catalyst::Permission.where(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: "export_all").destroy_all

      response, data = call_tool("demo_form_export_all", {})

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Forbidden")
    end
  end

  describe "bulk action tools" do
    let!(:records) { FactoryBot.create_list(:demo_form, 2, status: "draft", user:) }
    let(:ids) { records.map(&:id) }

    it "runs the action on each selected record" do
      _, data = call_tool("demo_form_bulk_approve", "record_ids" => ids)

      expect(data["success"]).to be(true)
      expect(data["success_count"]).to eq(2)
      expect(data["failure_count"]).to eq(0)
      expect(records.map { |r| r.reload.status }).to all(eq("published"))
    end

    it "resolves records through the index filters" do
      other = FactoryBot.create(:demo_form, :published, user:)

      _, data = call_tool("demo_form_bulk_approve", "filters" => {"status" => ["draft"], "user_id" => user.id.to_s})

      expect(data["success_count"]).to eq(2)
      expect(other.reload.status).to eq("published")
      expect(records.map { |r| r.reload.status }).to all(eq("published"))
    end

    it "requires record_ids or filters" do
      response, data = call_tool("demo_form_bulk_approve", {})

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("ArgumentError")
    end

    it "passes form fields to the bulk action code block" do
      _, data = call_tool("demo_form_bulk_status_update", "record_ids" => ids, "status" => "archived")

      expect(data["success_count"]).to eq(2)
      expect(records.map { |r| r.reload.status }).to all(eq("archived"))
    end

    it "reports partial failures with a reason per record" do
      allow_any_instance_of(DemoForm).to receive(:update!) do |instance, attrs|
        raise ActiveRecord::RecordInvalid, instance if attrs[:status].to_s == "published"
      end

      _, data = call_tool("demo_form_bulk_approve", "record_ids" => ids + [999_999])

      expect(data["failure_count"]).to eq(3)
      expect(data["failures"].map { |f| f["id"].to_s }).to include("999999")
      expect(data["failures"].find { |f| f["id"].to_s == "999999" }["reason"]).to include("not found")
      expect(data["error_message"]).to be_present
    end

    context "with display_if and alert callbacks" do
      let(:bulk_approve) { Catalyst::Models::Action.find_by(ct_model, name: "bulk_approve") }

      it "checks display_if once without a record, like the index page" do
        seen = []
        allow(bulk_approve).to receive(:display_if).and_return(->(arg) { seen.push(arg) })

        _, data = call_tool("demo_form_bulk_approve", "record_ids" => ids)

        expect(data["success_count"]).to eq(2)
        expect(seen).to eq([nil])
      end

      it "is forbidden when display_if hides the action" do
        allow(bulk_approve).to receive(:display_if).and_return(->(_) { false })

        response, data = call_tool("demo_form_bulk_approve", "record_ids" => ids)

        expect(response.error?).to be(true)
        expect(data["error"]).to eq("Forbidden")
        expect(records.map { |r| r.reload.status }).to all(eq("draft"))
      end

      it "passes the processor's invalid records to the error_message callback" do
        allow_any_instance_of(DemoForm).to receive(:update!).and_raise(StandardError, "locked")
        allow(bulk_approve).to receive(:error_message)
          .and_return(->(failed) { {body: "Failed: #{failed.map(&:failed_id).sort.join(",")}"} })

        _, data = call_tool("demo_form_bulk_approve", "record_ids" => ids)

        expect(data["error_message"]).to eq("Failed: #{ids.sort.join(",")}")
      end

      it "keeps the result when a message callback raises" do
        allow(bulk_approve).to receive(:success_message).and_return(->(_) { raise "boom" })

        _, data = call_tool("demo_form_bulk_approve", "record_ids" => ids)

        expect(data["success"]).to be(true)
        expect(data["message"]).to eq("2 rows were processed successfully")
      end

      it "reports one failure per record in bulk execution mode" do
        allow(bulk_approve).to receive(:execution_mode).and_return(:bulk)
        allow_any_instance_of(DemoForm).to receive(:update!).and_raise(StandardError, "locked")

        _, data = call_tool("demo_form_bulk_approve", "record_ids" => ids)

        expect(data["success_count"]).to eq(0)
        expect(data["failures"].map { |f| f["id"].to_s }).to match_array(ids.map(&:to_s))
        expect(data["failures"].pluck("reason")).to all(eq("locked"))
        expect(data["error_message"]).to eq("2 rows were unsuccessful: #{ids.join(", ")} - locked")
      end
    end

    it "does not include the record identifier twice in the error message" do
      allow_any_instance_of(DemoForm).to receive(:update!).and_raise(StandardError, "locked")

      _, data = call_tool("demo_form_bulk_approve", "record_ids" => [ids.first])

      identifier = data["failures"].first["record"]
      expect(data["failures"].first["reason"]).to eq("locked")
      expect(data["error_message"]).to eq("1 row was unsuccessful: #{identifier} - locked")
    end

    it "runs each record once when it is selected more than once" do
      _, data = call_tool("demo_form_bulk_approve", "record_ids" => [ids.first, ids.first.to_s])

      expect(data["success_count"]).to eq(1)
    end

    it "does not run the action when no record can be processed" do
      expect(Catalyst::BulkActionProcessor).not_to receive(:new)

      _, data = call_tool("demo_form_bulk_approve", "record_ids" => [999_999])

      expect(data).to include("success" => false, "success_count" => 0, "failure_count" => 1)
    end

    it "reports when the filters match no records" do
      expect(Catalyst::BulkActionProcessor).not_to receive(:new)

      _, data = call_tool("demo_form_bulk_approve", "filters" => {"status" => ["archived"], "user_id" => user.id.to_s})

      expect(data).to include("success" => false, "success_count" => 0, "error_message" => "No records matched the selection")
    end

    it "rejects unknown filters without running the action" do
      expect(Catalyst::BulkActionProcessor).not_to receive(:new)

      response, data = call_tool("demo_form_bulk_approve", "filters" => {"stauts" => ["draft"]})

      expect(response.error?).to be(true)
      expect(data).to include("error" => "ArgumentError")
      expect(data["message"]).to include("Unknown filters for DemoForm: stauts", "Allowed: status")
      expect(records.map { |r| r.reload.status }).to all(eq("draft"))
    end

    describe "with a search filter on the index" do
      before { truncate_tables!("demo_forms") }

      let!(:alpha) { FactoryBot.create(:demo_form, name: "Alpha", email: "one@example.com", status: "draft", user:) }
      let!(:beta) { FactoryBot.create(:demo_form, name: "Beta", email: "alpha@example.com", status: "draft", user:) }

      def build_filter(columns, type, **options)
        Catalyst::Models::Filter.new(db_column_name: columns, filter_type: type, options:)
      end

      def stub_filters(*filters)
        allow(Catalyst::Models::Action.find_by(ct_model, name: "index")).to receive(:filters).and_return(filters)
      end

      def statuses = [alpha, beta].map { |record| record.reload.status }

      %w[demo_form_bulk_approve demo_form_filtered_count].each do |tool_name|
        it "rejects the search and its first column in #{tool_name}" do
          %w[search name].each do |key|
            response, data = call_tool(tool_name, "filters" => {key => "alpha"})

            expect(response.error?).to be(true)
            expect(data["message"]).to start_with("Unknown filters for DemoForm: #{key}. Allowed: status, ")
          end
          expect(statuses).to eq(%w[draft draft])
        end

        it "says filters are not supported in #{tool_name} when the model only has a search" do
          stub_filters(build_filter(%i[name], :search))

          _, data = call_tool(tool_name, "filters" => {"name" => "alpha"})

          expect(data["message"]).to eq("DemoForm does not support filters")
          expect(statuses).to eq(%w[draft draft])
        end
      end

      it "applies a filter on the first search column, whichever is declared first" do
        search = build_filter(%i[email name], :search)
        email = build_filter(:email, :string)

        [[search, email], [email, search]].each do |filters|
          stub_filters(*filters)
          _, data = call_tool("demo_form_filtered_count", "filters" => {"email" => "alpha"})
          expect(data["record"]).to eq("count" => 1)
        end

        stub_filters(search, email)
        call_tool("demo_form_bulk_approve", "filters" => {"email" => "alpha"})
        expect(statuses).to eq(%w[draft published])
      end

      it "applies a filter called search" do
        without_partial_double_verification do
          allow(DemoForm).to receive(:email_search) { |value| DemoForm.where(email: value) }
        end
        stub_filters(build_filter(%i[name], :search), build_filter(:search, :string, filter_with: :email_search))

        call_tool("demo_form_bulk_approve", "filters" => {"search" => "alpha@example.com"})

        expect(statuses).to eq(%w[draft published])
      end
    end

    it "rejects filters with empty values without running the action" do
      expect(Catalyst::BulkActionProcessor).not_to receive(:new)

      response, data = call_tool("demo_form_bulk_approve", "filters" => {"status" => []})

      expect(response.error?).to be(true)
      expect(data["message"]).to eq("Filter values must not be empty: status")
    end

    it "never runs on unfiltered records when a value has the wrong type" do
      records
      wrong_values = {"email" => ["a"], "user_id" => [1], "status" => [["draft"]]}

      %w[demo_form_bulk_approve demo_form_filtered_count].product(wrong_values.to_a).each do |tool_name, (name, value)|
        response, data = call_tool(tool_name, "filters" => {name => value})

        expect(response.error?).to be(true), "#{tool_name} #{name}"
        expect(data["message"]).to eq("Invalid value for #{name}")
      end
      expect(DemoForm.where(id: records).pluck(:status)).to all(eq("draft"))
    end

    describe "with range filters" do
      let(:bad_ranges) { ["10 to 20", {}, {"min" => 10}, {"from" => nil}, {"from" => ""}] }

      before do
        truncate_tables!("demo_forms")
        [10, 40].each { |age| FactoryBot.create(:demo_form, name: age.to_s, age:, status: "draft", user:) }
      end

      def serve(tool_name, filters)
        request = {jsonrpc: "2.0", id: 1, method: "tools/call", params: {name: tool_name, arguments: {filters:}}}
        JSON.parse(Catalyst::Mcp::Server.build(user:).handle_json(request.to_json))["result"]
      end

      def published = DemoForm.where(status: "published").pluck(:name)

      it "runs only on the records in the range" do
        expect(JSON.parse(serve("demo_form_filtered_count", age: {from: 30}).dig("content", 0, "text"))["record"]).to eq("count" => 1)

        serve("demo_form_bulk_approve", age: {from: 5, to: 20})
        expect(published).to eq(["10"])
      end

      it "rejects a reversed range without running the action" do
        result = serve("demo_form_bulk_approve", age: {from: 40, to: 10})

        expect(result.dig("content", 0, "text")).to include("Invalid range for age: from is after to")
        expect(published).to be_empty
      end

      it "rejects a date that doesn't exist without running the action" do
        %w[demo_form_bulk_approve demo_form_filtered_count].each do |tool_name|
          result = serve(tool_name, created_at: {from: "2026-02-30"})

          expect(result).to include("isError" => true)
          expect(result.dig("content", 0, "text")).to include("Invalid date for created_at")
        end
        expect(published).to be_empty
      end

      it "never runs on unfiltered records when the range is badly shaped" do
        %w[demo_form_bulk_approve demo_form_filtered_count].product(bad_ranges).each do |tool_name, range|
          result = serve(tool_name, age: range)
          expect(result).to include("isError" => true), "#{tool_name} #{range}"
          expect(result.dig("content", 0, "text")).to start_with("Invalid arguments")

          response, = call_tool(tool_name, "filters" => {"age" => range})
          expect(response.error?).to be(true), "#{tool_name} #{range} without schema validation"
        end
        expect(published).to be_empty
      end
    end

    it "rejects filters that are not an object" do
      response, data = call_tool("demo_form_bulk_approve", "filters" => "status=draft")

      expect(response.error?).to be(true)
      expect(data["message"]).to eq("filters must be an object")
    end

    it "narrows record_ids with filters when both are given" do
      published = FactoryBot.create(:demo_form, :published, user:)

      _, data = call_tool("demo_form_bulk_approve", "record_ids" => [ids.first, published.id], "filters" => {"status" => ["draft"]})

      expect(data["success_count"]).to eq(1)
      expect(data["failures"]).to contain_exactly(include("id" => published.id, "reason" => "Record does not match the given filters"))
      expect(records.last.reload.status).to eq("draft")
    end
  end

  it "returns an alert's HTML-escaped body as plain text" do
    expect(Catalyst::Mcp::Tools::Models::ActionTool.send(:alert_body, {body: "Comment can&#39;t be blank"})).to eq("Comment can't be blank")
  end

  describe "tool offering" do
    def advertised_tool_names
      Catalyst::Mcp::Server.build.send(:list_tools, {})[:tools].pluck(:name)
    end

    it "advertises only the actions the role has permission for" do
      Catalyst::Permission.where(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: "approve").destroy_all

      names = advertised_tool_names
      expect(names).not_to include("demo_form_approve")
      expect(names).to include("demo_form_activate", "demo_form_bulk_approve", "demo_form_list",
        "demo_form_create", "demo_form_update")
    end

    it "still advertises permitted tools when Catalyst AI is disabled for the role" do
      role.update!(is_catalyst_ai_enabled: false)

      names = advertised_tool_names
      expect(names).to include("demo_form_approve", "demo_form_bulk_approve", "demo_form_list")
    end
  end

  describe "audit" do
    let!(:record) { FactoryBot.create(:demo_form, status: "draft", user:) }

    it "marks versions created by the action as via MCP with the acting user" do
      call_tool("demo_form_approve", "id" => record.id)

      version = record.versions.reorder(created_at: :desc).first
      expect(version.action_type).to eq("custom#{Catalyst::Mcp::AUDIT_MARKER}")
      expect(version.action_name).to eq("approve")
      expect(version.whodunnit).to eq(user.id.to_s)
    end
  end
end
